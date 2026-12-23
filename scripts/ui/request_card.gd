## 19.12. (Denkende Bewohner): kleine Karte, wenn das Dorf den Hüter um etwas bittet – das Spiel läuft weiter.
## Wer spricht, was er sagt, zwei bis drei Antworten. Inhalt kommt von fortress.labor.current_request() (Dorfrat, Bewohner).
extends PanelContainer

var _req := {}
var _who: Label
var _text: Label
var _row: HBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # verschwindet, solange ein Menü das Spiel anhält
	add_to_group("touch_blockers")
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", UiStyle.box(Color(0.05, 0.04, 0.035, 0.88), Color(0.85, 0.65, 0.4, 0.6)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	_who = UiStyle.label("", 20, Color(0.95, 0.75, 0.45))
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_who)
	_text = UiStyle.label("", 21, Color(0.92, 0.88, 0.8))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_text)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	v.add_child(_row)
	visible = false


func _process(_delta: float) -> void:
	var f := get_tree().get_first_node_in_group("fortress")
	var r: Dictionary = f.labor.current_request() if f and not get_tree().paused else {}
	if r.get("key", "") != _req.get("key", ""):
		_req = r
		_fill()
	if visible != not _req.is_empty():
		visible = not _req.is_empty()
	if visible:
		var vp := get_viewport_rect().size
		var w := minf(UiStyle.column(vp).size.x - 32.0, 620.0)
		size = Vector2(w, 0)
		position = Vector2(vp.x - w - 20.0 if vp.x > vp.y * 1.2 else (vp.x - w) / 2.0, maxf(150.0 + UiStyle.safe_top(get_viewport()), get_tree().get_first_node_in_group("hud").top_end + 8.0))


func _fill() -> void:
	for c in _row.get_children():
		c.queue_free()
	if _req.is_empty():
		return
	_who.text = _req["who"]
	_text.text = _req["text"]
	for a in _req["answers"]:
		var b := UiStyle.button(a[0], Color(0.85, 0.65, 0.4) if _row.get_child_count() == 0 else Color(0.6, 0.6, 0.65), 20, Vector2(0, 56))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cb: Callable = a[1]
		b.pressed.connect(func(): cb.call())
		_row.add_child(b)
	reset_size()
