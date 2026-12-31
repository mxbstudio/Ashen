## Update-Knopf der App (23.12., Max: „alles von alleine updaten“): fragt beim Start und beim Zurückkehren in die App
## nach dem neuesten Build. Antippen lädt nur die Spieldaten, prüft sie und startet das Spiel neu; boot.gd legt sie beim
## Start über die App. Spielstände liegen daneben und bleiben.
## Passt die Hülle nicht mehr (neues Godot, project.godot …), öffnet der Knopf wie früher die ganze APK im Browser.
## 25.12. (Max): Symbol unter „Menu“ oben rechts (im Hauptmenü ganz oben), immer da: ruhig = Antippen sucht nach Updates,
## glühend = Update bereit. Gefragt wird die Datei update.json im Release (web-export.yml) statt der GitHub-Schnittstelle:
## die erlaubt nur 60 Abfragen je Stunde und Internet-Adresse, und die teilt man sich im Mobilfunknetz mit vielen.
extends Node

const RELEASE := "https://github.com/mxbstudio/Ashen/releases/download/android/"
const PART := "user://update/download.part"
const HEADERS := ["User-Agent: Aschen-App"]
const CHECK_PAUSE := 60.0
const STALL := 20.0                # so lange ohne neue Daten = Verbindung weg

var _button: Button
var _http: HTTPRequest             # läuft gerade eine Abfrage?
var _load: HTTPRequest             # läuft gerade ein Download?
var _got := 0
var _stall_t := 0.0
var _checked := -INF
var _pack := {}                    # neueste Spieldaten: build, shell, name, size, sha256
var _action := _check              # was ein Tipp gerade tut (leer = nichts)
var _short := ""                   # Wort unter dem Symbol im Spiel …
var _long := ""                    # … und im Hauptmenü


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Boot.shell == "":
		set_process(false)
		return
	_button = UiStyle.icon_button("update", " ")
	_button.pressed.connect(func(): if _action.is_valid(): _action.call())
	add_child(_button)
	_show("", "", _check)
	_look_up()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and _button and not _pack \
			and Time.get_ticks_msec() / 1000.0 - _checked > CHECK_PAUSE:
		_look_up.call_deferred()   # während der Meldung sperrt Godot add_child


## Von Hand (Tipp auf das ruhige Symbol): sagt auch, wenn es nichts Neues gibt.
func _check() -> void:
	_show("…", "Searching …")
	_look_up(true)


func _look_up(by_hand := false) -> void:
	if _http:
		_http.queue_free()
	var http := HTTPRequest.new()
	_http = http
	http.timeout = 10.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h, body: PackedByteArray):
		http.queue_free()
		_http = null
		var d = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if d is Dictionary:
			_checked = Time.get_ticks_msec() / 1000.0
			if int(d["build"]) > Boot.build:
				_offer(d)
				return
		if by_hand:
			_answer("Latest" if d is Dictionary else "Offline",
					"You have the latest version" if d is Dictionary else "No connection, try again"))
	http.request(RELEASE + "update.json", HEADERS)


func _offer(d: Dictionary) -> void:
	_pack = d
	var n := "#%d" % d["build"]
	if d["shell"] == Boot.shell:
		_show(n, "Update " + n, _download)
		_toast("Update %s is ready (%d MB) – tap the glowing arrows" % [n, ceili(d["size"] / 1e6)])
	else:
		_show(n, "Install app " + n, func(): OS.shell_open(RELEASE + "Aschen.apk"))
		_toast("Ashen %s needs a fresh install – tap the glowing arrows" % n)


## Kurze Antwort am Knopf, danach ist er wieder ruhig.
func _answer(short: String, long: String) -> void:
	_show(short, long, _check)
	_toast(long)
	get_tree().create_timer(4.0).timeout.connect(func():
		if _short == short:
			_show("", "", _check))


func _toast(text: String) -> void:
	get_tree().call_group("hud", "toast", text, 5.0)


func _show(short: String, long: String, action := Callable()) -> void:
	_short = short
	_long = long
	_action = action
	var hot := not _pack.is_empty()
	_button.add_theme_color_override("icon_normal_color", Color(1.0, 0.62, 0.3) if hot else UiStyle.BONE)
	_button.add_theme_color_override("font_color", Color(1.0, 0.82, 0.62) if hot else UiStyle.BONE)
	var sb: GlutBox = _button.get_theme_stylebox("normal")
	sb.fill = Color(0.03, 0.035, 0.05, 0.6)
	sb.line = UiStyle.EMBER if hot else Color.TRANSPARENT
	sb.glow = Color(UiStyle.EMBER, 0.32) if hot else Color.TRANSPARENT


## Im Spiel das fünfte Symbol oben rechts, im Hauptmenü das einzige und ausgeschrieben.
func _place() -> void:
	var menu := get_tree().get_first_node_in_group("main_menu") as Control
	var in_menu := menu != null and menu.visible
	_button.text = _long if in_menu else _short
	_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if _button.text == "" else VERTICAL_ALIGNMENT_TOP
	UiStyle.place_corner(_button, 0 if in_menu else 4, in_menu)   # nie aus- und wieder einblenden: das verschluckt den Tipp
	if _button.text != "":
		_button.size.y = 66.0
		_button.position.x += 54.0 - _button.size.x   # ein langes Wort wächst nach links


func _download() -> void:
	_show("0 %", "Updating 0 %")
	_got = 0
	_stall_t = 0.0
	_load = HTTPRequest.new()
	_load.use_threads = true
	_load.download_chunk_size = 1 << 20
	_load.download_file = PART
	add_child(_load)
	_load.request_completed.connect(func(result: int, code: int, _h, _b):
		_finish(result == HTTPRequest.RESULT_SUCCESS and code == 200))
	if _load.request(RELEASE + _pack["name"], HEADERS) != OK:
		_finish(false)


func _process(delta: float) -> void:
	_place()
	if _load == null:
		return
	var got := _load.get_downloaded_bytes()
	_stall_t = 0.0 if got != _got else _stall_t + delta
	_got = got
	_short = "%d %%" % mini(int(100.0 * got / _pack["size"]), 100)
	_long = "Updating " + _short
	if _stall_t > STALL:
		_load.cancel_request()
		_finish(false)


## Erst wenn die Prüfsumme stimmt, bekommt die Datei ihren richtigen Namen – ein halber Download wird nie geladen.
func _finish(ok: bool) -> void:
	_load.queue_free()
	_load = null
	if not ok or FileAccess.get_sha256(PART) != _pack["sha256"] \
			or DirAccess.rename_absolute(PART, Boot.DIR + _pack["name"]) != OK:
		_pack = {}   # der nächste Tipp fragt neu, falls inzwischen ein neuerer Build da ist
		_answer("Failed", "Update failed, tap to try again")
		return
	Boot.confirm()   # Fehlstarts zählen für die neuen Daten von vorn
	var save := get_tree().get_first_node_in_group("save")
	if save and save.enabled and not save.finished:
		_show("Restart", "Restart to update", _restart)
		_toast("Update loaded – tap the glowing arrows to restart")   # mitten im Lauf nicht von selbst neu starten
	else:
		_restart()


func _restart() -> void:
	var save := get_tree().get_first_node_in_group("save")
	if save and save.enabled and not save.finished:
		save.manual_save()   # sagt auch, warum es gerade nicht geht (Belagerung, Hüter tot)
		if not save.can_save():
			return
	_show("…", "Restarting …")
	if OS.create_instance([]) == -1:
		_show("Reopen", "Close and reopen Ashen")
		_toast("Update loaded – close and reopen Ashen")
