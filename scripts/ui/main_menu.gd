## Hauptmenü (17.12., Max): hier landet man beim Start und nach Sieg/Niederlage. Bild = Max' Midjourney-Ebenen
## (18.12., assets/ui/menue/ebenen/): Himmel, Runenkreis, Feuer, Wächter, Lager bewegen sich ganz langsam gegeneinander
## (8-s-Schleife), der Kreis atmet, Glut steigt hinter dem Wächter auf, der Saum regt sich, Feuerschein auf dem Boden.
## Das Feuer selbst steht still (Max). Titel „ASHEN“ in Max' Schrift, drei Knöpfe im gemalten Rahmen (knopf.png):
## „Continue“, „New Run“, „Legacy“.
## Nach dem Ende steht das Ergebnis über dem Kreis. „New Run“ (Herkunft, Lage, Glut-Grad) und „Legacy“ (mit Erbe-Asche
## freischalten) öffnen sich über dem abgedunkelten Bild. Erst nach der Wahl wird automatisch gespeichert.
extends Control

@export var save_game: Node
@export var touch_controls: Control

const ART := Vector2(1408, 2816)   # Lagen in Pixeln des Originalbilds
const PLATES := [Rect2(345, 2281, 715, 113), Rect2(345, 2423, 715, 113), Rect2(345, 2566, 715, 114)]
const LOOP := 8.0                  # Sekunden einer Bewegungsschleife
## Ebenen von hinten nach vorn: Bild, Lage in Originalpixeln, Verschiebung (x, y) in Originalpixeln über die Schleife
const LAYERS := [
	["himmel.jpg", Rect2(0, 0, 1408, 2816), Vector2.ZERO],
	["kreis.png", Rect2(162, 110, 1069, 1455), Vector2(0, 1.2)],
	["feuer.png", Rect2(0, 638, 1408, 1777), Vector2(2.4, 0.8)],
	["waechter.png", Rect2(455, 959, 531, 1320), Vector2(5, 1)],
	["lager.png", Rect2(0, 2172, 1408, 644), Vector2(10, 2)],
]
const HEM := """shader_type canvas_item;
// Saum des Wächters regt sich kaum in der Hitze
void fragment() {
	float hem = smoothstep(0.62, 0.9, UV.y);
	COLOR = texture(TEXTURE, UV + vec2(hem * 0.004 * sin(UV.y * 60.0 + TIME * 1.57), 0.0)) * COLOR;
}"""
const GLOW := """shader_type canvas_item;
// Feuerschein flackert langsam auf dem Boden vor dem Feuer
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float m = clamp(1.0 - abs(UV.x - 0.5) * 2.0, 0.0, 1.0) * smoothstep(0.1, 0.35, UV.y) * smoothstep(0.85, 0.5, UV.y);
	c.rgb *= 1.0 + 0.1 * m * sin(TIME * 1.57 + 0.4);
	COLOR = c * COLOR;
}"""
const TEXT := Color(0.96, 0.86, 0.72)
const EMBER := Color(1, 0.5, 0.2)

var _data := {}
var _end := {}                     # Ergebnis des gerade beendeten Laufs: title, text, won
var _art: Control                  # Bild (mittig, so hoch wie der Bildschirm), darin Schrift und Knöpfe
var _layers: Array = []           # TextureRects der Ebenen (Reihenfolge wie LAYERS)
var _glow: TextureRect             # Runenkreis noch einmal additiv: Atmen
var _title: Label
var _ring_on := 1.0                # beim Öffnen zündet der Kreis
var _k := 1.0
var _edges: Array = []
var _embers: CPUParticles2D
var _info: Label                   # Spielstand ganz unten
var _plates: Array = []            # die drei Knöpfe in den Rahmen
var _result_box: PanelContainer
var _result: VBoxContainer         # Ergebnis nach Sieg/Niederlage
var _dim: ColorRect                # Unterseiten: Bild abgedunkelt
var _scroll: ScrollContainer
var _box: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	visible = false
	clip_contents = true
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	var backdrop := TextureRect.new()   # Breitbild: dasselbe Bild dunkel über den ganzen Bildschirm
	backdrop.texture = load("res://assets/ui/menue/ebenen/himmel.jpg")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.modulate = Color(0.1, 0.09, 0.08)
	add_child(backdrop)
	_art = Control.new()
	_art.clip_contents = true
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_embers = _make_embers()
	for l in LAYERS:
		var r := TextureRect.new()
		r.texture = load("res://assets/ui/menue/ebenen/" + l[0])
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var code: String = {"waechter.png": HEM, "lager.png": GLOW}.get(l[0], "")
		if code != "":
			r.material = ShaderMaterial.new()
			r.material.shader = Shader.new()
			r.material.shader.code = code
		if l[0] == "waechter.png":
			_art.add_child(_embers)   # Glut steigt hinter dem Wächter auf
		_art.add_child(r)
		_layers.append(r)
		if l[0] == "kreis.png":
			_glow = TextureRect.new()
			_glow.texture = r.texture
			_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_glow.material = CanvasItemMaterial.new()
			_glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			_art.add_child(_glow)
	_title = UiStyle.label("ASHEN", 16, Color(0.93, 0.9, 0.85))
	var fv := FontVariation.new()
	fv.base_font = load("res://assets/ui/fonts/Ashen.otf")
	fv.spacing_glyph = 30
	_title.add_theme_font_override("font", fv)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_title.add_theme_constant_override("shadow_offset_y", 4)
	_art.add_child(_title)
	for side in 2:   # Breitbild: Bildränder links und rechts laufen ins Dunkel aus
		var e := TextureRect.new()
		var gt := GradientTexture2D.new()
		gt.gradient = Gradient.new()
		gt.gradient.set_color(0, Color(0, 0, 0, 0.9 if side == 0 else 0.0))
		gt.gradient.set_color(1, Color(0, 0, 0, 0.0 if side == 0 else 0.9))
		e.texture = gt
		e.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.add_child(e)
		_edges.append(e)
	_info = UiStyle.label("", 16, Color(0.9, 0.82, 0.72, 0.75))
	_art.add_child(_info)
	for i in 3:
		var b := _button()
		_art.add_child(b)
		_plates.append(b)
	_skin(_art)   # die drei Knöpfe im gemalten Rahmen
	_result_box = PanelContainer.new()   # Ergebnis auf dunklem Grund über dem Runenkreis
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.01, 0.01, 0.75)
	sb.border_color = Color(EMBER, 0.4)
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.set_content_margin_all(14)
	_result_box.add_theme_stylebox_override("panel", sb)
	_result_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.add_child(_result_box)
	_result = VBoxContainer.new()
	_result.mouse_filter = Control.MOUSE_FILTER_IGNORE   # der Kasten darf nie Finger abfangen
	_result.add_theme_constant_override("separation", 4)
	_result_box.add_child(_result)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.8)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_scroll = ScrollContainer.new()   # 16.12.: Startfenster „Neuer Lauf“ ist am Handy länger als der Bildschirm
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiStyle.keep_in_column(_scroll, 40)
	add_child(_scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 22)
	_scroll.add_child(_box)
	resized.connect(_layout)
	_show(true)
	_fade_in()
	# 16.12.: Ein Lauf mit eigener Lage baut die Welt neu – dafür wird die Szene neu geladen, danach geht es hier weiter
	if Run.pending == "start":
		Run.pending = ""
		Run.apply_start(save_game.fortress, save_game.player)
		owner.intro()
		get_tree().create_timer(0.5).timeout.connect(func(): get_tree().call_group("hud", "toast", Run.summary(), 6.0))
		_close()
		return
	_data = save_game.read()
	if Run.pending == "load" and not _data.is_empty():
		Run.pending = ""
		_continue()
		return
	if _data.is_empty():
		save_game.delete_save()   # kaputter oder alter Stand -> weg damit
		if save_game.old_layout:   # 34. Chat: Stand von vor den Waben
			get_tree().create_timer(1.5).timeout.connect(func(): get_tree().call_group("hud", "toast",
					"The village is now built in hexes – the old save no longer fits, the game starts anew."))
	_main()


func _make_embers() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.amount = 50
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0.1, -1)
	p.spread = 25.0
	p.gravity = Vector2(3, -6)
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 40.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.85, 0.5, 0.0))
	ramp.add_point(0.1, Color(1, 0.7, 0.3, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.9, 0.2, 0.05, 0.0))
	p.color_ramp = ramp
	return p


## Bild blendet aus dem Schwarz auf, kurz danach zündet der Runenkreis.
func _fade_in() -> void:
	_art.modulate = Color(0, 0, 0, 1)
	create_tween().tween_property(_art, "modulate", Color.WHITE, 1.8)
	_ring_on = 0.0
	var t := create_tween()
	t.tween_interval(0.9)
	t.tween_property(self, "_ring_on", 1.0, 1.4)


## Bild so hoch wie der Bildschirm (am Handy-Hochformat links/rechts etwas abgeschnitten, im Breitbild laufen die
## Ränder ins Dunkel aus); Schrift und Knöpfe sitzen in den gemalten Rahmen.
func _layout() -> void:
	var vp := size
	var k := vp.y / ART.y
	var w := ART.x * k
	_art.position = Vector2((vp.x - w) * 0.5, 0)
	_art.size = Vector2(w, vp.y)
	_k = k
	_place(_title, Rect2(60, 150, 1288, 330), k)
	_title.add_theme_font_size_override("font_size", int(270 * k))
	for i in 2:
		_edges[i].visible = vp.x > w
		_edges[i].size = Vector2(w * 0.14, vp.y)
		_edges[i].position = Vector2(0.0 if i == 0 else w * 0.86, 0)
	_embers.position = Vector2(704, 2000) * k
	_embers.emission_rect_extents = Vector2(380, 200) * k
	_embers.scale = Vector2.ONE * maxf(k * 1.6, 0.4)
	_place(_info, Rect2(240, 2700, 930, 0), k)
	_info.add_theme_font_size_override("font_size", maxi(int(30 * k), 11))
	for i in 3:
		_place(_plates[i], PLATES[i], k)
		_plates[i].add_theme_font_size_override("font_size", int(60 * k))
	_result.get_children().map(func(c): c.add_theme_font_size_override("font_size", maxi(int(c.get_meta("px") * k), 11)))
	await get_tree().process_frame   # umgebrochene Texte kennen ihre Höhe erst nach der Breite
	_place(_result_box, Rect2(300, 560, 810, 0), k)
	_result_box.custom_minimum_size.x = 810 * k
	_result_box.reset_size()   # Höhe neu aus dem Text (sonst blieb sie von einem schmalen ersten Durchlauf riesig)


## Langsame Schleife: Ebenen verschieben sich gegeneinander, Himmel zoomt kaum merklich, Kreis atmet.
func _process(_delta: float) -> void:
	if not visible or _layers.is_empty():
		return
	var t := fmod(Time.get_ticks_msec() / 1000.0, LOOP) / LOOP * TAU
	var s := sin(t)
	var c := cos(t)
	for i in LAYERS.size():
		var l: Array = LAYERS[i]
		var r: Rect2 = l[1]
		var d: Vector2 = l[2]
		if i == 0:
			r = r.grow(r.size.x * 0.003 * (1.0 - c))
		r.position += Vector2(d.x * s, d.y * c)
		_place(_layers[i], r, _k)
	_glow.position = _layers[1].position
	_glow.size = _layers[1].size
	var pulse := 0.5 + 0.5 * sin(t - 1.2)
	_layers[1].modulate.a = (0.35 + 0.65 * _ring_on) * (0.82 + 0.18 * pulse)
	_glow.modulate.a = _ring_on * 0.3 * pulse


func _place(c: Control, r: Rect2, k: float) -> void:
	c.position = r.position * k
	c.size = r.size * k


## Knopf unten im Bild (Rahmen aus knopf.png über _skin).
func _button() -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 0.8, 0.5))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(TEXT, 0.3))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	b.add_theme_constant_override("outline_size", 4)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	return b


## Knöpfe der Unterseiten im Stil der gemalten Rahmen (ausgeschnitten aus Max' Bild, assets/ui/menue/knopf.png).
## Gewählte Einträge („▶ …“) glühen wärmer.
const KNOPF := preload("res://assets/ui/menue/knopf.png")
func _skin(root: Node) -> void:
	for b in root.find_children("*", "Button", true, false):
		var picked: bool = b.text.begins_with("▶ ")
		for st in ["normal", "hover", "pressed", "disabled"]:
			var sb := StyleBoxTexture.new()
			sb.texture = KNOPF
			sb.texture_margin_left = 60
			sb.texture_margin_right = 60
			sb.texture_margin_top = 28
			sb.texture_margin_bottom = 28
			sb.content_margin_left = 34
			sb.content_margin_right = 34
			sb.content_margin_top = 10
			sb.content_margin_bottom = 10
			sb.modulate_color = {"normal": Color(1.45, 1.1, 0.85) if picked else Color.WHITE, "hover": Color(1.3, 1.1, 0.95),
					"pressed": Color(1.6, 1.25, 1.0), "disabled": Color(0.55, 0.55, 0.55, 0.75)}[st]
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", Color(1, 0.8, 0.5) if picked else TEXT)
		b.add_theme_color_override("font_hover_color", Color(1, 0.85, 0.6))
		b.add_theme_color_override("font_disabled_color", Color(TEXT, 0.35))


func _set_plate(i: int, text: String, cb: Callable, enabled := true) -> void:
	var b: Button = _plates[i]
	b.text = text
	b.disabled = not enabled
	for c in b.pressed.get_connections():
		b.pressed.disconnect(c["callable"])
	b.pressed.connect(func(): Sfx.play("pickup"); cb.call())


## Unterseite (New Run, Legacy) über dem abgedunkelten Bild öffnen.
func _clear() -> void:
	for c in _box.get_children():
		c.queue_free()
	_set_sub(true)


func _set_sub(on: bool) -> void:
	_dim.visible = on
	_scroll.visible = on
	for c in [_info] + _plates:
		c.visible = not on
	_result_box.visible = not on and not _end.is_empty()


func _main() -> void:
	_set_sub(false)
	for c in _result.get_children():
		c.queue_free()
	if not _end.is_empty():   # Ergebnis des Laufs, der gerade zu Ende ging
		var won: bool = _end["won"]
		_result.add_child(_line("VICTORY" if won else "DEFEAT", Color(1, 0.8, 0.4) if won else Color(1, 0.35, 0.25), 54))
		_result.add_child(_line(_end["title"], TEXT, 64))
		_result.add_child(_line(_end["text"], Color(1, 1, 1, 0.8), 34))
	_set_plate(0, "Continue", _continue, not _data.is_empty())
	_set_plate(1, "New Run", _new_run)
	_set_plate(2, "Legacy", _legacy_screen)
	_info.text = save_game.summary(_data) if not _data.is_empty() else ""
	if _info.text != "":
		_info.text += "\na new run deletes the saved game"
	if _end.is_empty() and OS.has_feature("web"):
		_show_load_time(_info)
	_layout.call_deferred()


func _line(text: String, col: Color, px: int) -> Label:
	var l := UiStyle.label(text, 16, col)
	l.set_meta("px", px)
	return l


## Sieg oder Niederlage (main.gd): Erbe gutschreiben, Spielstand löschen, Hauptmenü mit dem Ergebnis zeigen.
func show_end(title: String, text: String, won := false) -> void:
	if visible:
		return
	touch_controls.reset()
	if not save_game.finished:
		text += "\n\n" + save_game.credit_run(won)   # 16.12.: Asche-Erbe
	save_game.game_finished()
	_end = {"title": title, "text": text, "won": won}
	_data = {}
	_main()
	_show(true)
	_fade_in()


func _continue() -> void:
	var r: Dictionary = _data.get("run", {})
	if str(r.get("lage", "bach")) != Run.lage or int(r.get("seed", 0)) != Run.world_seed:
		Run.lage = str(r.get("lage", "bach"))   # Welt dieses Laufs bauen, dann laden
		Run.world_seed = int(r.get("seed", 0))
		Run.pending = "load"
		get_tree().reload_current_scene()
		return
	var t := Time.get_ticks_msec()
	save_game.apply(_data)
	get_tree().call_group("hud", "toast", "Game loaded (%.1f s)" % ((Time.get_ticks_msec() - t) / 1000.0))
	_close()


func _close() -> void:
	touch_controls.reset()
	_show(false)
	save_game.enabled = true


## Menü offen: Spiel steht, die 3D-Welt wird nicht gezeichnet (spart am Handy), die Bedienung des Spiels
## (eigene Ebene UI) ist ausgeblendet.
func _show(on: bool) -> void:
	visible = on
	get_tree().paused = on
	get_viewport().disable_3d = on
	get_node("../../UI").visible = not on


# --- Neuer Lauf (16.12., Wiederspielwert): Herkunft, Glut-Grad, Erbe ---------------------------------------------

const OPEN := ["bauern", "koehler", "fluechtlinge", "bach"]   # von Anfang an offen (Herkünfte, Lage), der Rest kostet Erbe-Asche
var _offer: Array = []             # diese Herkünfte stehen zur Wahl (3 zufällige der offenen)
var _pick := ""
var _glut := 0
var _lage := "bach"
var _curse_order: Array = []       # Flüche in zufälliger Reihenfolge: Glut-Grad n = die ersten n


func _new_run() -> void:
	var e := _erbe()
	var open: Array = (OPEN + Array(e.get("open", []))).filter(func(id): return Run.ORIGINS.has(id))
	open.shuffle()
	_offer = open.slice(0, 3)
	_offer = _offer.filter(func(id): return Run.ORIGINS.has(id))
	_pick = _offer[0]
	_curse_order = Run.CURSES.keys()
	_curse_order.shuffle()
	_run_screen()


func _run_screen() -> void:
	_clear()
	var e := _erbe()
	var ash := int(e.get("asche", 0))
	_box.add_child(UiStyle.label("New Run", 52, Color(1, 0.7, 0.35)))
	_box.add_child(UiStyle.label("Legacy: %d ash · %d runs · best: %d nights" % [ash, int(e.get("runs", 0)),
			int(e.get("best", 0))], 22, Color(0.8, 0.8, 0.78)))
	_box.add_child(UiStyle.label("Who comes through the gate with you?", 28, Color(1, 0.85, 0.6)))
	for id in _offer:
		var o: Dictionary = Run.ORIGINS[id]
		var b := UiStyle.button(("▶ " if id == _pick else "") + o["name"] + "\n" + o["text"],
				Color(0.55, 0.95, 0.55) if id == _pick else Color(0.8, 0.8, 0.8), 21, Vector2(0, 80))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func(): _pick = id; _run_screen())
		_box.add_child(b)
	var open: Array = OPEN + Array(e.get("open", []))
	_box.add_child(UiStyle.label("Where do you make camp?", 28, Color(1, 0.85, 0.6)))
	for id in Run.LAGEN:
		if not open.has(id):
			continue
		var l: Dictionary = Run.LAGEN[id]
		var b := UiStyle.button(("▶ " if id == _lage else "") + l["name"] + "\n" + l["text"],
				Color(0.55, 0.95, 0.55) if id == _lage else Color(0.8, 0.8, 0.8), 21, Vector2(0, 80))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func(): _lage = id; _run_screen())
		_box.add_child(b)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	var minus := UiStyle.button("−", Color(1, 0.7, 0.4), 34, Vector2(90, 80))
	minus.disabled = _glut <= 0
	minus.pressed.connect(func(): _glut -= 1; _run_screen())
	row.add_child(minus)
	var grade := UiStyle.label("Ember Grade %d\n+%d %% legacy" % [_glut, roundi(Config.glut_bonus * _glut * 100)], 24,
			Color(1, 0.55, 0.3) if _glut > 0 else Color(1, 1, 1, 0.8))
	grade.custom_minimum_size.x = 240   # sonst bricht der Text am Handy Buchstabe für Buchstabe um
	row.add_child(grade)
	var plus := UiStyle.button("+", Color(1, 0.7, 0.4), 34, Vector2(90, 80))
	plus.disabled = _glut >= Run.GLUT_MAX
	plus.pressed.connect(func(): _glut += 1; _run_screen())
	row.add_child(plus)
	_box.add_child(row)
	var lines := []
	for i in _glut:
		var c: Dictionary = Run.CURSES[_curse_order[i]]
		lines.append("%s: %s" % [c["name"], c["text"]])
	_box.add_child(UiStyle.label("\n".join(lines) if _glut > 0 else "no curses", 20, Color(1, 0.6, 0.45, 0.9)))
	_box.add_child(UiStyle.label("%d nights – a boss comes on nights %d and %d, the Avatar on the last." % [
			Config.nights_to_win, Config.boss_night_every, Config.boss_night_every * 2], 18, Color(1, 1, 1, 0.55)))
	var go := UiStyle.button("Through the Gate", Color(0.5, 0.9, 0.5), 34, Vector2(0, 110))
	go.pressed.connect(_start_run)
	_box.add_child(go)
	var back := UiStyle.button("‹ Back", Color(0.7, 0.7, 0.75), 22, Vector2(0, 64))
	back.pressed.connect(_main)
	_box.add_child(back)
	_skin(_box)
	UiStyle.pass_touch(_box)


## Legacy (17.12.): Erbe ansehen und mit Erbe-Asche Herkünfte und Lagen freischalten (vorher in „New Run“).
func _legacy_screen() -> void:
	_clear()
	var e := _erbe()
	var ash := int(e.get("asche", 0))
	_box.add_child(UiStyle.label("Legacy", 52, Color(1, 0.7, 0.35)))
	_box.add_child(UiStyle.label("%d ash · %d runs · best: %d nights" % [ash, int(e.get("runs", 0)), int(e.get("best", 0))],
			24, Color(0.85, 0.82, 0.78)))
	_box.add_child(UiStyle.label("Every run leaves ash behind: per night survived, for victory and from your storage. "
			+ "Spend it to bring new people and new lands into your next run.", 19, Color(1, 1, 1, 0.6)))
	var open: Array = OPEN + Array(e.get("open", []))
	_box.add_child(UiStyle.label("Origins", 28, Color(1, 0.85, 0.6)))
	_locked(Run.ORIGINS, open, ash)
	_box.add_child(UiStyle.label("Camps", 28, Color(1, 0.85, 0.6)))
	_locked(Run.LAGEN, open, ash)
	var back := UiStyle.button("‹ Back", Color(0.7, 0.7, 0.75), 22, Vector2(0, 64))
	back.pressed.connect(_main)
	_box.add_child(back)
	_skin(_box)
	UiStyle.pass_touch(_box)


## Knöpfe „Freischalten“ für Herkünfte bzw. Lagen, die noch nicht offen sind (offene stehen als erledigt da).
func _locked(defs: Dictionary, open: Array, ash: int) -> void:
	for id in defs:
		var o: Dictionary = defs[id]
		var have := open.has(id)
		var b := UiStyle.button(("✓ %s\n%s" if have else "Unlock: %s (%d ash)\n%s") % ([o["name"], o["text"]] if have else
				[o["name"], o["price"], o["text"]]), Color(0.55, 0.85, 0.55) if have else Color(0.75, 0.7, 0.6), 19, Vector2(0, 74))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = not have and ash < int(o["price"])
		if not have:   # Freigeschaltete nicht noch einmal kaufen (pass_touch macht alle Knöpfe wieder antippbar)
			b.pressed.connect(func(): _unlock(id, defs))
		_box.add_child(b)


## Erbe laden; doppelt Freigeschaltetes (18.12., Max: „Monk“ stand zweimal zur Wahl) einmal streichen und erstatten.
func _erbe() -> Dictionary:
	var e: Dictionary = save_game.erbe()
	var seen: Array = []
	for id in e.get("open", []):
		if seen.has(id):
			var defs: Dictionary = Run.ORIGINS if Run.ORIGINS.has(id) else Run.LAGEN
			e["asche"] = int(e.get("asche", 0)) + int(defs.get(id, {}).get("price", 0))
		else:
			seen.append(id)
	if seen.size() != Array(e.get("open", [])).size():
		e["open"] = seen
		save_game.erbe_write(e)
	return e


func _unlock(id: String, defs: Dictionary) -> void:
	var e := _erbe()
	var price := int(defs[id]["price"])
	if int(e.get("asche", 0)) < price or Array(e.get("open", [])).has(id):
		return
	e["asche"] = int(e["asche"]) - price
	e["open"] = Array(e.get("open", [])) + [id]
	save_game.erbe_write(e)
	Sfx.play("pickup")
	_legacy_screen()


func _start_run() -> void:
	save_game.delete_save()
	Config.reset()   # Flüche und Herkunft des alten Laufs (nach Sieg/Niederlage) zurücknehmen
	Run.begin(_pick, _lage, _glut, _curse_order.slice(0, _glut))
	Run.pending = "start"   # Welt mit der neuen Lage bauen, danach geht es in _ready weiter
	get_tree().reload_current_scene()


## 53. Chat (Ladezeit messen): wie lange der Start auf Max' Handy dauert, aufgeteilt in Download (Engine + Spieldaten,
## „Speicher“ = kam aus dem Browser-Zwischenspeicher), Engine starten und Spiel aufbauen (bis zum ersten Bild).
func _show_load_time(label: Label) -> void:
	if not OS.has_feature("web"):
		return
	for i in 2:
		await get_tree().process_frame
	var r := str(JavaScriptBridge.eval("""(function(){var d=0,kb=0;performance.getEntriesByType('resource').forEach(
			function(e){if(/\\.(wasm|pck)$/.test(e.name)){d=Math.max(d,e.responseEnd);kb+=e.transferSize/1024;}});
			return d+','+performance.now()+','+kb;})()""")).split(",")
	if r.size() < 3:
		return
	var dl := float(r[0]) / 1000.0
	var total := float(r[1]) / 1000.0
	var game := Time.get_ticks_msec() / 1000.0
	label.text += ("\n" if label.text != "" else "") + "Start %.1f s: download %.1f s (%s) · engine %.1f s · game %.1f s" % [total, dl,
			"Memory" if float(r[2]) < 100 else "%d MB" % int(float(r[2]) / 1024), maxf(total - dl - game, 0), game]
