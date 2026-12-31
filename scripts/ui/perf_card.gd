## Messkarte für die Bildrate (31.12., Max: am Handy messen und als Screenshot schicken): misst jede Belagerung von der Glocke
## bis zum Ende und zeigt danach eine Karte. Nur an, wenn Config.perf_card (Knopf oben im Werte-Menü); aus kostet sie nichts.
## Pausen (Karten-Auswahl, Menüs) und die Zeit in einer anderen App zählen nicht mit.
extends Panel

const DIM := Color(0.92, 0.88, 0.81, 0.6)
const HITCH := 0.1                 # s – ab so langen Bildern spürt man einen Hänger
const SKIP := 5                    # so viele Bilder nach einer Pause zählen nicht (die Bremse von 15 FPS wirkt noch nach)
const MIN_SECONDS := 10            # kürzere Messungen ergeben keine Karte

var _siege: Node                   # läuft gerade eine Messung? (dann diese Belagerung)
var _skip := 0
var _last := 0                     # µs – Beginn des vorigen Bildes
var _mark := 0                     # µs – hier begann das Rechnen dieses Bildes (0 = noch nicht)
var _logic := 0.0                  # s – so lange rechnete das Spiel im vorigen Bild
var _frames := PackedFloat32Array()
var _on_time := 0
var _hitches := 0
var _logic_sum := 0.0
var _sec := {}                     # laufende Sekunde: t, n, logic
var _secs: Array = []              # fertige Sekunden: fps, logic (ms), foes, draws, res (%)
var _head := ""
var _setup: Array = []


func _ready() -> void:
	visible = false
	add_to_group("touch_blockers")
	var sb: GlutBox = UiStyle.panel()
	sb.fill.a = 0.96
	add_theme_stylebox_override("panel", sb)
	var b := UiStyle.button("Close", UiStyle.EMBER, 24, Vector2(0, 64))
	b.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	b.offset_left = 20
	b.offset_right = -20
	b.offset_top = -76
	b.offset_bottom = -12
	b.pressed.connect(func(): _secs.clear())
	add_child(b)


func measuring() -> bool:
	return _siege != null


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_OUT,
			NOTIFICATION_APPLICATION_FOCUS_IN]:
		_skip = SKIP


func _process(_delta: float) -> void:
	var s := get_tree().get_first_node_in_group("siege") if Config.perf_card else null
	if s and not s.active:
		s = null
	if s != _siege:
		if _siege:
			_finish()
		if s:
			_begin(s)
	if _siege:
		_measure()
	visible = Config.perf_card and _siege == null and not _secs.is_empty() and not get_tree().paused
	if visible:
		var col := UiStyle.column(get_viewport_rect().size)
		size = Vector2(minf(col.size.x - 24.0, 696.0), 640.0)
		position = Vector2(col.get_center().x, col.size.y * 0.5) - size / 2.0


func _begin(s: Node) -> void:
	_siege = s
	_secs.clear()
	_frames.clear()
	_on_time = 0
	_hitches = 0
	_logic_sum = 0.0
	_logic = 0.0
	_sec = {"t": 0.0, "n": 0, "logic": 0.0}
	_skip = SKIP
	_mark = 0
	get_tree().physics_frame.connect(_start_mark)
	get_tree().process_frame.connect(_start_mark)
	RenderingServer.frame_pre_draw.connect(_end_mark)
	var f: Node = s.fortress
	_head = "Night %d, %s, %d residents, %d buildings" % [f.day, "horde" if s.night_id == "swarm" else s.night_id,
			f.residents.size(), f.buildings.size()]


func _start_mark() -> void:
	if _mark == 0:
		_mark = Time.get_ticks_usec()


func _end_mark() -> void:
	_logic = (Time.get_ticks_usec() - _mark) / 1e6 if _mark else 0.0
	_mark = 0


func _measure() -> void:
	var now := Time.get_ticks_usec()
	var dt := (now - _last) / 1e6      # echte Zeit; Godots delta ist bei Rucklern gekappt
	_last = now
	if get_tree().paused:
		_skip = SKIP
	if _skip > 0:
		_skip -= 1
		return
	_frames.append(dt)
	_logic_sum += _logic
	if dt < 1.5 / _goal():
		_on_time += 1
	if dt > HITCH:
		_hitches += 1
	_sec.t += dt
	_sec.n += 1
	_sec.logic += _logic
	if _sec.t >= 1.0:
		_secs.append({"fps": _sec.n / _sec.t, "logic": _sec.logic / _sec.n * 1000.0, "foes": _siege.attackers_alive(),
				"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				"res": roundi(get_viewport().scaling_3d_scale * 100.0)})
		_sec = {"t": 0.0, "n": 0, "logic": 0.0}


func _goal() -> float:
	return Config.eco(60.0, 30.0)


func _finish() -> void:
	_siege = null
	get_tree().physics_frame.disconnect(_start_mark)
	get_tree().process_frame.disconnect(_start_mark)
	RenderingServer.frame_pre_draw.disconnect(_end_mark)
	if _secs.size() < MIN_SECONDS:
		_secs.clear()
		return
	var px := DisplayServer.window_get_size()
	var res := _secs.map(func(e): return e.res)
	_setup = ["%s, 3D resolution %d to %d %%, automatic %s" % [Config.eco("Full Glory", "Battery Saver (max 30 FPS)"),
			res.min(), res.max(), "on" if Config.render_auto else "off"],
			"%s %s, %s, %d×%d" % [OS.get_model_name(), "browser" if OS.has_feature("web") else OS.get_name(),
			RenderingServer.get_video_adapter_name(), px.x, px.y]]
	queue_redraw()


func _draw() -> void:
	if _secs.is_empty() or _siege:
		return
	var font := get_theme_default_font()
	var x := 24.0
	var w := size.x - 48.0
	var text := func(s: String, y: float, fs: int, col: Color, px := x, pw := w, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		draw_string(font, Vector2(px, y), s, al, pw, fs, col)
	var total := 0.0
	for t in _frames:
		total += t
	var slow := _frames.duplicate()
	slow.sort()
	slow.reverse()
	slow = slow.slice(0, maxi(slow.size() / 100, 1))
	var slow_t := 0.0
	for t in slow:
		slow_t += t
	text.call("Performance  " + DebugOverlay.build(), 40, 28, UiStyle.BONE)
	text.call("%s, %d:%02d min" % [_head, int(total) / 60, int(total) % 60], 70, 20, DIM)

	# vier Hauptwerte
	var cells := [["%.0f" % (_frames.size() / total), "average FPS"], ["%.0f" % (slow.size() / slow_t), "FPS, slowest 1 %"],
			["%d %%" % floori(100.0 * _on_time / _frames.size()), "on time for %d FPS" % _goal()], [str(_hitches), "hitches over 0.1 s"]]
	for i in 4:
		var cx := x + w / 4.0 * i
		text.call(cells[i][0], 126, 44, UiStyle.BONE, cx, w / 4.0)
		text.call(cells[i][1], 150, 17, DIM, cx, w / 4.0)

	# zwei Verläufe über dieselbe Zeit, darin die schlechteste Sekunde
	var low := 0
	var most := 1
	for i in _secs.size():
		if _secs[i].fps < _secs[low].fps:
			low = i
		most = maxi(most, _secs[i].foes)
	text.call("FPS (line at %d)" % _goal(), 186, 17, DIM)
	_strip(Rect2(x, 196, w, 120), "fps", maxf(_goal() * 1.1, _secs.map(func(e): return e.fps).max()), UiStyle.BONE, low, _goal())
	text.call("Enemies (most %d)" % most, 342, 17, DIM)
	_strip(Rect2(x, 352, w, 60), "foes", most, Color(0.62, 0.64, 0.7), low)

	var e: Dictionary = _secs[low]
	text.call("Worst second, %d:%02d: %.0f FPS, %d enemies" % [low / 60, low % 60, e.fps, e.foes], 446, 22, UiStyle.EMBER)
	text.call("Game logic %.0f of %.0f ms per frame, %d draw calls, 3D %d %%" % [e.logic, 1000.0 / e.fps, e.draws, e.res], 474, 19, UiStyle.BONE)
	text.call("Whole siege: game logic %.0f of %.0f ms per frame" % [_logic_sum / _frames.size() * 1000.0,
			total / _frames.size() * 1000.0], 500, 19, UiStyle.BONE)
	text.call(_setup[0], 526, 17, DIM)
	text.call(_setup[1], 549, 17, DIM)


## Verlauf eines Werts über alle Sekunden als Balken, die schlechteste Sekunde glüht; line = Ziel-Linie (0 = keine).
func _strip(r: Rect2, key: String, top: float, col: Color, low: int, line := 0.0) -> void:
	draw_rect(r, Color(1, 1, 1, 0.04))
	var step := r.size.x / _secs.size()
	for i in _secs.size():
		var h: float = r.size.y * _secs[i][key] / top
		draw_rect(Rect2(r.position.x + i * step, r.end.y - h, maxf(step - 1.0, 1.0), h), UiStyle.EMBER if i == low else Color(col, 0.7))
	if line > 0.0:
		var y := r.end.y - r.size.y * line / top
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(UiStyle.BONE, 0.35), 1.0)
