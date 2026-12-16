## Debug-Anzeige (läuft immer, als "Autoload").
## - oben links: Build-Version, FPS und frei setzbare Werte (DebugOverlay.watch("Name", wert))
## - darunter: die letzten Fehlermeldungen in Rot
## - "Bitte Handy drehen", wenn das Handy quer gehalten wird (nur auf Touch-Geräten)
## Antippen der Info-Zeile blendet die Details ein/aus (standardmäßig eingeklappt).
extends CanvasLayer

const MAX_ERRORS := 6

var _catcher := ErrorCatcher.new()
var _info: Label
var _errors: RichTextLabel
var _rotate: ColorRect
var _watched := {}
var _error_lines: Array = []       # [text, restzeit, verschwindet?]
var _error_count := 0
var _rotate_dismissed := false     # „Trotzdem spielen“ gedrückt
var _details := false
var _build := "lokal"
var _alive_t := 3.0                # Web: alle 5 s „lebe noch“ + Stand in den Browser schreiben (Absturz-Suche, 19. Chat)
var _last_error := ""
var _crash_shown := false


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	OS.add_logger(_catcher)
	_build = _read_build_info()
	_build_ui()
	_check_update()


## Merkt sich einen Wert, der in der Anzeige erscheinen soll.
func watch(key: String, value) -> void:
	_watched[key] = value


## Eigene Meldung in die Fehlerliste schreiben (z. B. für Hinweise beim Testen).
func note(text: String) -> void:
	_add_error_line("[color=#ffd75a]Info: %s[/color]" % text, false)
	_error_lines[-1][1] = 6.0   # Hinweise verschwinden nach 6 s
	_error_lines[-1][2] = true


## 16.12. (Max): Die App fragt einmal beim Start bei GitHub, ob es eine neuere APK gibt (Release „android“, Text
## „Build #N“). Wenn ja, erscheint oben „Update laden“: öffnet den Download im Browser, danach „Installieren“ tippen.
## Gleicher Schlüssel → der Spielstand bleibt. Keine weiteren Abfragen im Hintergrund.
const RELEASE_API := "https://api.github.com/repos/mxbstudio/Ashen/releases/tags/android"
const APK_URL := "https://github.com/mxbstudio/Ashen/releases/download/android/Aschen.apk"


func _check_update() -> void:
	if not OS.has_feature("android"):
		return
	var mine := _build.trim_prefix("#").get_slice(" ", 0).to_int()
	if mine <= 0:
		return
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h, body: PackedByteArray):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var d = JSON.parse_string(body.get_string_from_utf8())
		if not d is Dictionary:
			return
		var m := RegEx.create_from_string("Build #(\\d+)").search(str(d.get("body", "")))
		if m and m.get_string(1).to_int() > mine:
			_offer_update(m.get_string(1).to_int()))
	http.request(RELEASE_API, ["User-Agent: Aschen-App", "Accept: application/vnd.github+json"])


func _offer_update(n: int) -> void:
	var b := UiStyle.button("Update #%d laden" % n, Color(0.5, 0.9, 0.5), 26, Vector2(320, 80))
	b.add_to_group("touch_blockers")
	b.position = Vector2(get_viewport().get_visible_rect().size.x / 2.0 - 160.0, 70.0)
	b.pressed.connect(func(): OS.shell_open(APK_URL); b.queue_free())
	add_child(b)


func _read_build_info() -> String:
	var f := FileAccess.open("res://build_info.txt", FileAccess.READ)
	if f == null:
		return "lokal"
	return f.get_as_text().strip_edges()


func _build_ui() -> void:
	var font_size := 18

	_info = Label.new()
	_info.add_to_group("touch_blockers")
	_info.position = Vector2(8, 4)
	_info.add_theme_font_size_override("font_size", font_size)
	_info.add_theme_color_override("font_color", Color(0.9, 0.9, 0.8, 0.85))
	_info.add_theme_color_override("font_outline_color", Color.BLACK)
	_info.add_theme_constant_override("outline_size", 6)
	_info.mouse_filter = Control.MOUSE_FILTER_STOP
	_info.gui_input.connect(_on_info_input)
	add_child(_info)

	_errors = RichTextLabel.new()
	_errors.bbcode_enabled = true
	_errors.fit_content = true
	_errors.scroll_active = false
	_errors.position = Vector2(8, 34)
	_errors.add_theme_font_size_override("normal_font_size", 18)
	_errors.add_theme_color_override("font_outline_color", Color.BLACK)
	_errors.add_theme_constant_override("outline_size", 5)
	_errors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_errors)

	# Vollflächiger Hinweis bei Hochformat
	_rotate = ColorRect.new()
	_rotate.color = Color(0, 0, 0, 0.95)
	_rotate.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rotate.mouse_filter = Control.MOUSE_FILTER_STOP
	var lbl := Label.new()
	lbl.text = "Bitte Handy drehen\n(Hochformat)"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_font_size_override("font_size", 48)
	lbl.add_theme_color_override("font_color", Color(1, 0.75, 0.4))
	_rotate.add_child(lbl)
	# Falls die Meldung doch einmal falsch erscheint (z. B. am PC): wegtippen
	var skip := Button.new()
	skip.text = "Trotzdem spielen"
	skip.add_theme_font_size_override("font_size", 28)
	skip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	skip.offset_left = -160
	skip.offset_right = 160
	skip.offset_top = -120
	skip.offset_bottom = -50
	skip.pressed.connect(func(): _rotate_dismissed = true)
	_rotate.add_child(skip)
	_rotate.visible = false
	add_child(_rotate)


func _on_info_input(event: InputEvent) -> void:
	# Nur die Maus: Ein Tipp kommt zusätzlich als Maus-Ereignis an (und ein Klick als Touch) – beides
	# auszuwerten schaltete die Details zweimal um, also gar nicht.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_details = not _details


func _add_error_line(text: String, is_error := true) -> void:
	if is_error:
		_error_count += 1
		text = "[color=#ff5a4d]%s[/color]" % text.replace("[", "(")
	_error_lines.append([text, 0.0, false])
	while _error_lines.size() > MAX_ERRORS:
		_error_lines.pop_front()


func _process(_delta: float) -> void:
	for e in _catcher.take():
		_add_error_line(e)
		_last_error = e
	if OS.has_feature("web"):
		_alive_t -= _delta
		if _alive_t <= 0.0:
			_alive_t = 5.0
			_web_alive()

	var size := get_viewport().get_visible_rect().size
	_rotate.visible = size.x > size.y and _is_phone() and not _rotate_dismissed

	_info.position.y = 4.0 + UiStyle.safe_top(get_viewport())   # 54. Chat: unter dem Kamera-Loch
	var txt := "Aschen %s · %d FPS" % [_build, Engine.get_frames_per_second()]
	if _error_count > 0:
		txt += " · %d Fehler" % _error_count
	if _details:
		# 31. Chat (FPS-Suche): wie groß wird gezeichnet, wie lange rechnen die Skripte, wie viele Zeichenaufrufe?
		# Viel Zeit im Bild, aber wenig für Skripte -> die Grafikkarte bremst (Auflösung senken hilft).
		var vp := get_viewport()
		txt += "\nBild %d×%d · 3D %d %% · Skripte %.1f ms · Zeichenaufrufe %d" % [vp.size.x, vp.size.y,
				roundi(vp.scaling_3d_scale * 100.0), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
		for k in _watched:
			txt += "\n%s: %s" % [k, str(_watched[k])]
	elif _watched.has("Leistungstest"):
		txt += " · Test " + str(_watched["Leistungstest"])   # immer zu sehen (in derselben Zeile)
	_info.text = txt

	for e in _error_lines:
		e[1] -= _delta
	_error_lines = _error_lines.filter(func(e): return not e[2] or e[1] > 0.0)
	_errors.visible = not _error_lines.is_empty()
	# unterhalb der Festungsanzeige, damit nichts verdeckt wird
	_errors.position.y = maxf(_info.position.y + _info.size.y + 4, 340.0)
	_errors.size.x = size.x * 0.6
	var lines := []
	for e in _error_lines:
		lines.append(e[0])
	_errors.text = "\n".join(lines)


## Absturz-Suche (19. Chat, Max: „Spiel 2× abgestürzt“): Die Webseite (export_presets.cfg → head_include) merkt sich
## Fehler, verlorene Grafik und Sitzungen, die nicht sauber endeten. Das Spiel schreibt alle 5 s seinen Stand dazu
## (Build, Tag, Speicher, Knoten, Gegner, letzter Fehler) und zeigt beim nächsten Start, was beim letzten Mal passiert ist.
func _web_alive() -> void:
	var fort := get_tree().get_first_node_in_group("fortress")
	var st := "%s, Tag %s, %d MB, %d Knoten, %d Gegner, %d FPS" % [_build, str(fort.get("day")) if fort else "-",
			int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
			get_tree().get_nodes_in_group("enemies").size(), Engine.get_frames_per_second()]
	if _last_error != "":
		st += ", letzter Fehler: " + _last_error.left(120)
	JavaScriptBridge.eval("window.aschenAlive && window.aschenAlive(%s)" % JSON.stringify(st))
	if not _crash_shown:
		_crash_shown = true
		var log = JavaScriptBridge.eval("window.aschenCrash ? window.aschenCrash() : ''", true)
		if log is String and log != "":
			var arr = JSON.parse_string(log)
			if arr is Array:
				for line in arr:
					_add_error_line("[color=#ffd75a]Letztes Mal: %s[/color]" % str(line).replace("[", "("), false)
					_error_lines[-1][1] = 40.0
					_error_lines[-1][2] = true


## Nur auf echten Handys/Tablets nach dem Drehen fragen. (Früher: "hat Touch-Bildschirm" –
## das melden aber auch viele PC-Browser, z. B. Windows-Laptops mit Touch.)
func _is_phone() -> bool:
	return OS.has_feature("web_android") or OS.has_feature("web_ios") \
			or OS.has_feature("android") or OS.has_feature("ios")
