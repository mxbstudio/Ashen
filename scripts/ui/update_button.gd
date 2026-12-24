## Update-Knopf der App (23.12., Max: „alles von alleine updaten“): fragt beim Start und beim Zurückkehren in die App
## (höchstens alle 10 min) bei GitHub nach dem neuesten Build. Antippen lädt nur die Spieldaten, prüft sie und startet das
## Spiel neu; boot.gd legt sie beim Start über die App. Spielstände liegen daneben und bleiben.
## Passt die Hülle nicht mehr (neues Godot, project.godot …), öffnet der Knopf wie früher die ganze APK im Browser.
extends Node

const RELEASE_API := "https://api.github.com/repos/mxbstudio/Ashen/releases/tags/android"
const APK_URL := "https://github.com/mxbstudio/Ashen/releases/download/android/Aschen.apk"
const PART := "user://update/download.part"
const HEADERS := ["User-Agent: Aschen-App"]
const CHECK_PAUSE := 600.0
const STALL := 20.0                # so lange ohne neue Daten = Verbindung weg

var _button: Button
var _load: HTTPRequest             # läuft gerade ein Download?
var _got := 0
var _stall_t := 0.0
var _checked := -INF
var _pack := {}                    # angebotene Spieldaten: name, size, digest, browser_download_url
var _ready_to_restart := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_check()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready():
		_check.call_deferred()   # während der Meldung sperrt Godot add_child


func _check() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if Boot.shell == "" or _load or _ready_to_restart or now - _checked < CHECK_PAUSE:
		return
	_checked = now
	var http := HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h, body: PackedByteArray):
		http.queue_free()
		var d = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if d is Dictionary and not _load:
			_offer(d))
	http.request(RELEASE_API, HEADERS)


func _offer(release: Dictionary) -> void:
	var newest := Boot.build
	for a in release.get("assets", []):
		var file: String = a["name"]
		if file.ends_with("-%s.pck" % Boot.shell) and file.get_slice("-", 1).to_int() > newest \
				and str(a.get("digest", "")).begins_with("sha256:"):
			newest = file.get_slice("-", 1).to_int()
			_pack = a
	if newest > Boot.build:
		_show("Update #%d (%d MB)" % [newest, ceili(_pack["size"] / 1e6)], _download)
		return
	var m := RegEx.create_from_string("Build #(\\d+)").search(str(release.get("body", "")))
	if m and m.get_string(1).to_int() > Boot.build:
		_show("Install app #%s" % m.get_string(1), func(): OS.shell_open(APK_URL))


func _show(text: String, action := Callable()) -> void:
	if _button:
		_button.queue_free()
	_button = UiStyle.button(text, Color(0.5, 0.9, 0.5), 26, Vector2(320, 80))
	_button.add_to_group("touch_blockers")
	_button.position = Vector2(get_viewport().get_visible_rect().size.x / 2.0 - 160.0, 70.0)
	_button.disabled = not action.is_valid()
	_button.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.8))
	if action.is_valid():
		_button.pressed.connect(action)
	add_child(_button)


func _download() -> void:
	_show("Updating 0 %")
	_got = 0
	_stall_t = 0.0
	_load = HTTPRequest.new()
	_load.use_threads = true
	_load.download_chunk_size = 1 << 20
	_load.download_file = PART
	add_child(_load)
	_load.request_completed.connect(func(result: int, code: int, _h, _b):
		_finish(result == HTTPRequest.RESULT_SUCCESS and code == 200))
	if _load.request(_pack["browser_download_url"], HEADERS) != OK:
		_finish(false)


func _process(delta: float) -> void:
	if _load == null:
		return
	var got := _load.get_downloaded_bytes()
	_stall_t = 0.0 if got != _got else _stall_t + delta
	_got = got
	_button.text = "Updating %d %%" % mini(int(100.0 * got / _pack["size"]), 100)
	if _stall_t > STALL:
		_load.cancel_request()
		_finish(false)


## Erst wenn die Prüfsumme stimmt, bekommt die Datei ihren richtigen Namen – ein halber Download wird nie geladen.
func _finish(ok: bool) -> void:
	_load.queue_free()
	_load = null
	if not ok or "sha256:" + FileAccess.get_sha256(PART) != _pack["digest"] \
			or DirAccess.rename_absolute(PART, Boot.DIR + _pack["name"]) != OK:
		_checked = -INF
		_show("Update failed – retry", _check)
		return
	Boot.confirm()   # Fehlstarts zählen für die neuen Daten von vorn
	_ready_to_restart = true
	var save := get_tree().get_first_node_in_group("save")
	if save and save.enabled and not save.finished:
		_show("Restart to update", _restart)   # mitten im Lauf nicht von selbst neu starten
	else:
		_restart()


func _restart() -> void:
	var save := get_tree().get_first_node_in_group("save")
	if save and save.enabled and not save.finished:
		save.manual_save()   # sagt auch, warum es gerade nicht geht (Belagerung, Hüter tot)
		if not save.can_save():
			return
	_show("Restarting …")
	if OS.create_instance([]) == -1:
		_show("Close and reopen Ashen")
