## Werte-Menü: wichtige Spielwerte im Spiel mit − / + verändern und sofort ausprobieren.
## "Änderungen anzeigen" listet alles auf, was vom Standard abweicht – zum Abschreiben
## oder Kopieren, damit wir die Werte danach fest in config.gd übernehmen.
## Pausiert das Spiel, solange es offen ist. Gilt bis zum Schließen des Browsers
## (auch "Neu starten" behält die eingestellten Werte).
extends Control

@export var touch_controls: Control

const PerfTest := preload("res://scripts/perf_test.gd")
const SoundPanel := preload("res://scripts/ui/sound_panel.gd")

## [Anzeigename, Wert in Config (oder "sfx"), Minimum, Maximum, Schritt, Hinweis]
## Einträge mit nur einem Text sind Überschriften.
const ENTRIES := [
	# 28. Chat (Wunsch Max): auf die wichtigsten ~40 Werte gekürzt – alle übrigen stehen weiter in config.gd.
	["Ansicht & Technik"],
	["Düstere Farben (Farbe nur im Licht)", "look_grade", 0, 1.5, 0.05, "0 = Bild wie vorher"],
	["Filmkörnung", "look_grain", 0, 2, 0.1, "nur mit düsteren Farben"],
	["Wucht (Kamerastoß, Trefferstopp)", "impact", 0, 2, 0.1, "0 = aus, 1 = normal"],
	["Kamera-Breite m (Zoom)", "camera_width", 8, 32, 1, "auch: zwei Finger, +/− oder Mausrad"],
	["Mauer vor dem Helden: Deckkraft", "wall_fade_alpha", 0.05, 1, 0.05, "1 = nie durchsichtig (vorher 0,18)"],
	["Lesbar an (1) / aus (0)", "readable", 0, 1, 1, "39. Chat: kaum Unschärfe, mehr Grundlicht, ruhiger Boden, Randlicht"],
	["Randlicht an Figuren", "readable_rim", 0, 1.5, 0.05, "nur mit „Lesbar“"],
	["Helligkeit", "brightness", 0, 1, 0.05, "0 = so dunkel wie bis #266, 1 = keine Dunkelheit"],
	["Angreifer sichtbar s", "attacker_reveal", 0, 6, 0.5, "nach einem Treffer am Helden, auch hinten/im Dunkeln"],
	["Schatten an (1) / aus (0)", "shadows", 0, 1, 1, "Bäume, Felsen, Gebäude"],
	["Grafik: Auflösung 3D", "render_scale", 0.3, 1.0, 0.05, "weniger = mehr FPS, Bedienung bleibt scharf"],
	["Aschewelt (matte Farben grau)", "look_ashworld", 0, 1, 0.1, "0 = aus, Glut und Feuerschein bleiben farbig"],
	["Kupferstich am Lichtrand", "look_engrave", 0, 1, 0.1, "0 = aus"],
	["Grafik: Auflösung automatisch", "render_auto", 0, 1, 1, "1 = bei wenig FPS kurz gröber zeichnen"],
	["Grafik: Lichtkarte m je Punkt", "light_map_m", 0.05, 0.5, 0.05, "mehr = mehr FPS, weichere Schatten"],
	["Bedienung am PC: Größe", "ui_scale_pc", 0.4, 1.2, 0.1, "Handy: immer 1"],
	["Lautstärke dB", "sfx", -30, 6, 2, ""],
	["Held"],
	["Laufgeschwindigkeit", "player_speed", 3.0, 10.0, 0.5, ""],
	["Sichelhieb-Schaden", "sickle_damage", 4, 40, 1, ""],
	["Lichtpfeil-Schaden", "bow_damage", 3, 30, 1, ""],
	["Laterne: Brenndauer s", "lantern_burn_time", 60, 480, 20, ""],
	["Start & Vorräte"],
	["Bewohner am Start", "residents_start", 1, 12, 1, "ab Neustart"],
	["Holz am Start", "fire_wood_start", 5, 60, 5, "ab Neustart"],
	["Holz-Reserve fürs Feuer", "fire_wood_reserve", 0, 30, 1, "darunter nimmt niemand Holz (vorher 5)"],
	["Getreide am Start", "food_start", 5, 300, 5, "ab Neustart"],
	["Feuer: Sekunden pro Holz", "fire_seconds_per_wood", 5, 60, 5, ""],
	["Nahrung: Sekunden pro Bewohner", "food_seconds_per_person", 60, 600, 30, ""],
	["Bauen: Arbeit pro Baustelle (s)", "build_seconds", 10, 180, 5, ""],
	["Bewohner"],
	["Neuer Bewohner alle … s", "survivor_interval", 60, 900, 30, ""],
	["Energie: s Arbeit bis leer", "energy_awake_seconds", 60, 900, 15, ""],
	["Stimmung: Tempo pro s", "mood_rate", 0.02, 1.0, 0.02, ""],
	["Können: schneller je Stufe", "skill_bonus", 0, 0.5, 0.05, ""],
	["Bewohner: Leben", "resident_hp", 5, 100, 5, ""],
	["Waren"],
	["Farm: Wachsen bis reif (s)", "field_grow_seconds", 60, 1800, 60, ""],
	["Farm: Getreide je Rasterfeld", "field_yield", 1, 8, 1, ""],
	["Bäckerei: s je Backgang", "bakery_seconds", 5, 120, 5, ""],
	["Bäckerei mit Mühle: s je Backgang", "mill_bake_seconds", 5, 120, 5, ""],
	["Milch je Kuh und Tag", "milk_per_cow", 0, 10, 0.5, ""],
	["Eier je Huhn und Tag", "eggs_per_hen", 0, 2, 0.1, ""],
	["Wolle je Schaf und Tag", "wool_per_sheep", 0, 4, 0.5, ""],
	["Stall schlachtet: s je Tier", "butcher_seconds", 10, 240, 10, ""],
	["Verderben je Tag (Fleisch, Milch, Fisch)", "spoil_per_day", 0, 0.5, 0.02, "Anteil"],
	["Abwechslung: Energie je Stufe", "diet_energy", 0, 10, 1, ""],
	["Belagerung"],
	["Erste Belagerung in Nacht", "siege_first_night", 1, 20, 1, ""],
	["Angreifer pro Belagerung", "siege_size", 4, 50, 2, ""],
	["Anstieg je Belagerung", "siege_growth", 0, 20, 1, ""],
	["Gegner stärker je Tag (+)", "enemy_power_per_day", 0.0, 0.3, 0.01, "0,08 = +8 %"],
	["Max. Gegner gleichzeitig", "max_enemies", 4, 30, 2, "Leistung!"],
	["Torleben", "gate_health", 50, 600, 25, "ab der nächsten Reparatur"],
	["Nächte bis zum Sieg", "nights_to_win", 2, 60, 1, ""],
	["Boss alle … Nächte", "boss_night_every", 0, 25, 1, "0 = keine"],
	["Nacht-Boss: Leben", "siege_boss_hp", 200, 5000, 100, "erster Boss"],
	["Kleiner Boss: Leben", "miniboss_hp", 100, 2000, 50, "erster"],
	["Rottenführer: Beute-Chance", "loot_mini_chance", 0, 1, 0.05, "Rune oder Talisman"],
	["Nacht-Boss: Beute-Chance", "loot_boss_chance", 0, 1, 0.05, "Rune oder Talisman"],
	["Sicht"],
	["Dunkelheit nachts", "darkness_night", 0, 1, 0.02, "1 = schwarz"],
	["Im Dunkeln ganz sichtbar bis m", "sight_near", 0, 10, 0.5, ""],
	["Tag: Sichtfeld hell", "day_glow", 0, 1.5, 0.1, "1 = wie Morgengrauen, 0 = aus"],
]

var _box: VBoxContainer
var _value_labels := {}
var _changes_label: Label
var _menu_button: Button
var _save_button: Button             # „Speichern“ unter „Werte“ (55. Chat, Wunsch Max)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24
	scroll.offset_right = -24
	UiStyle.keep_in_column(scroll, 24)
	scroll.offset_top = 60
	scroll.offset_bottom = -150
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_box)
	_box.add_child(UiStyle.label("Werte einstellen", 40, Color(1, 0.8, 0.45)))
	_box.add_child(UiStyle.label("Mit − / + ändern, dann „Weiter“ und ausprobieren.", 22, Color(1, 1, 1, 0.6)))
	for e in ENTRIES:
		if e.size() == 1:
			var h := UiStyle.label(e[0], 30, Color(1, 0.75, 0.4))
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_box.add_child(h)
		else:
			_box.add_child(_row(e))
	var show := UiStyle.button("Änderungen anzeigen / kopieren", Color(0.5, 0.7, 1.0), 24, Vector2(0, 80))
	show.pressed.connect(_show_changes)
	_box.add_child(show)
	_changes_label = UiStyle.label("", 22, Color(0.8, 0.9, 1.0))
	_box.add_child(_changes_label)
	_box.add_child(UiStyle.label("Leistungstest (Die Mauer)", 30, Color(1, 0.75, 0.4)))
	_box.add_child(UiStyle.label("So viele Träger laufen im Lager hin und her. Nach 13 s steht das Ergebnis oben links – bitte an Claude schicken.", 20, Color(1, 1, 1, 0.6)))
	var perf_row := HBoxContainer.new()
	perf_row.add_theme_constant_override("separation", 8)
	for n in [40, 80, 120]:
		var b := UiStyle.button("%d Träger" % n, Color(0.9, 0.8, 0.5), 24, Vector2(0, 80))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_start_perf.bind(n))
		perf_row.add_child(b)
	_box.add_child(perf_row)
	var perf_stop := UiStyle.button("Leistungstest beenden", Color(0.7, 0.7, 0.7), 24, Vector2(0, 70))
	perf_stop.pressed.connect(_stop_perf)
	_box.add_child(perf_stop)
	var reset := UiStyle.button("Alles auf Standard", Color(0.7, 0.7, 0.7), 24, Vector2(0, 80))
	reset.pressed.connect(_reset_all)
	_box.add_child(reset)
	UiStyle.pass_touch(_box)
	# fester "Weiter"-Knopf unten
	var done := UiStyle.button("Weiter", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
	done.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	done.offset_left = 24
	done.offset_right = -24
	UiStyle.keep_in_column(done, 24)
	done.offset_top = -130
	done.offset_bottom = -30
	done.pressed.connect(close)
	add_child(done)
	# kleiner Knopf oben rechts zum Öffnen (über der Rohstoff-Leiste, dreizehnter Chat)
	_menu_button = UiStyle.button("Werte", Color(0.7, 0.7, 0.8), 15, Vector2(76, 28))
	_menu_button.add_to_group("touch_blockers")
	_menu_button.pressed.connect(open)
	add_sibling.call_deferred(_menu_button)
	# Klang-Menü (vierzehnter Chat) – eigener Knopf „Klänge“ links daneben
	var sounds := Control.new()
	sounds.set_script(SoundPanel)
	sounds.name = "Sounds"
	sounds.touch_controls = touch_controls
	add_sibling.call_deferred(sounds)
	_save_button = UiStyle.button("Speichern", Color(0.6, 0.85, 1.0), 15, Vector2(76, 28))
	_save_button.add_to_group("touch_blockers")
	_save_button.pressed.connect(func(): get_tree().call_group("save", "manual_save"))
	add_sibling.call_deferred(_save_button)


func _process(_delta: float) -> void:
	if _menu_button.is_inside_tree():
		var vp := get_viewport_rect().size
		_menu_button.size = _menu_button.custom_minimum_size
		_menu_button.position = Vector2(UiStyle.column(vp).end.x - _menu_button.size.x - 6.0,
				1.0 + UiStyle.safe_top(get_viewport()))   # oben rechts
		var show := not get_tree().paused
		if _menu_button.visible != show:
			_menu_button.visible = show
		if _save_button.is_inside_tree():
			_save_button.size = _save_button.get_combined_minimum_size()
			_save_button.position = _menu_button.position + Vector2(_menu_button.size.x - _save_button.size.x,
					_menu_button.size.y + 4.0)   # unter „Werte“, rechtsbündig
			_save_button.visible = show


func _row(e: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name := UiStyle.label(e[0] + ("\n(%s)" % e[5] if e[5] != "" else ""), 22)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var minus := UiStyle.button("−", Color(1, 0.6, 0.4), 34, Vector2(80, 70))
	minus.pressed.connect(_step.bind(e, -1))
	row.add_child(minus)
	var val := UiStyle.label(_fmt(_read_value(e[1])), 26, Color(1, 0.9, 0.6))
	val.custom_minimum_size = Vector2(110, 0)
	row.add_child(val)
	_value_labels[e[1]] = val
	var plus := UiStyle.button("+", Color(0.5, 0.9, 0.5), 34, Vector2(80, 70))
	plus.pressed.connect(_step.bind(e, 1))
	row.add_child(plus)
	return row


func _read_value(key: String) -> float:
	return Sfx.volume_db if key == "sfx" else float(Config.get(key))


func _write_value(key: String, v: float) -> void:
	if key == "sfx":
		Sfx.volume_db = v
		Sfx.play("pickup", 0.0, 0.0)
		return
	var old = Config.get(key)
	if typeof(old) == TYPE_BOOL:
		Config.set(key, v > 0.5)
	else:
		Config.set(key, int(v) if typeof(old) == TYPE_INT else v)
	Config.keep_as_default(key)


func _fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _step(e: Array, dir: int) -> void:
	var v := clampf(_read_value(e[1]) + e[4] * dir, e[2], e[3])
	_write_value(e[1], v)
	_value_labels[e[1]].text = _fmt(_read_value(e[1]))
	_changes_label.text = ""


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	for e in ENTRIES:
		if e.size() > 1:
			_value_labels[e[1]].text = _fmt(_read_value(e[1]))


func close() -> void:
	visible = false
	get_tree().paused = false
	Config.save_settings({"sfx": Sfx.volume_db})   # Werte im Browser merken


## Alles auflisten, was vom ursprünglichen Standard abweicht.
func _show_changes() -> void:
	var lines := []
	for e in ENTRIES:
		if e.size() == 1:
			continue
		var now := _read_value(e[1])
		var orig: float = -6.0 if e[1] == "sfx" else float(Config.original(e[1]))
		if not is_equal_approx(now, orig):
			lines.append("%s: %s → %s" % [e[0], _fmt(orig), _fmt(now)])
	var text := "Keine Änderungen." if lines.is_empty() else "\n".join(lines)
	_changes_label.text = text.replace("→", "->")
	DisplayServer.clipboard_set("Aschen Werte:\n" + text)
	if not lines.is_empty():
		_changes_label.text += "\n(in die Zwischenablage kopiert)"


func _start_perf(n: int) -> void:
	PerfTest.stop_all(get_tree())
	var t := Node3D.new()
	t.set_script(PerfTest)
	t.count = n
	get_tree().current_scene.add_child(t)
	close()


func _stop_perf() -> void:
	PerfTest.stop_all(get_tree())
	DebugOverlay._watched.erase("Leistungstest")
	close()


func _reset_all() -> void:
	for e in ENTRIES:
		if e.size() == 1:
			continue
		if e[1] == "sfx":
			Sfx.volume_db = -6.0
		else:
			Config.set(e[1], Config.original(e[1]))
			Config.keep_as_default(e[1])
		_value_labels[e[1]].text = _fmt(_read_value(e[1]))
	_changes_label.text = "Auf Standard zurückgesetzt."
	Config.save_settings()
