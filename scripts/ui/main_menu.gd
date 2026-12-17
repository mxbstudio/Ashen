## Hauptmenü (17.12., Max): hier landet man beim Start und nach Sieg/Niederlage. Bild aus Max' Midjourney-Ebenen
## (assets/ui/menue/, Vorlagen docs/konzept/ki/ui/hauptmenue/): Himmel, Runenkreis, Feuer, Wächter, Lager – Feuer
## flackert, Kreis pulsiert, Glut steigt auf. Oben „ASHEN“, unten „Continue“ / „New Run“ und das Erbe; nach dem Ende
## steht das Ergebnis darüber. „New Run“ öffnet die Wahl von Herkunft, Lage und Glut-Grad über dem abgedunkelten Bild.
## Erst nach der Wahl wird automatisch gespeichert.
extends Control

@export var save_game: Node
@export var touch_controls: Control

## Ebenen in Pixeln des Originalbilds (1408 × 2816), Bilder auf 75 % verkleinert und zugeschnitten.
const ART_SIZE := Vector2(1408, 2816)
const LAYERS := [
	["himmel.jpg", Rect2(0, 0, 1408, 2816)],
	["kreis.png", Rect2(172, 119, 1049, 1438)],
	["feuer.png", Rect2(0, 647, 1408, 1759)],
	["held.png", Rect2(464, 969, 514, 1302)],
	["lager.png", Rect2(0, 2180, 1408, 636)],
]
const FIRE_SHADER := """shader_type canvas_item;
void fragment() {
	vec2 uv = UV;
	float h = smoothstep(1.0, 0.2, uv.y);   // unten ruhig, oben flackert es stärker
	uv.x += (sin(uv.y * 40.0 + TIME * 5.0) + sin(uv.y * 17.0 - TIME * 3.1 + uv.x * 9.0)) * 0.0035 * h;
	uv.y += sin(uv.x * 25.0 + TIME * 4.0) * 0.003 * h;
	vec4 c = texture(TEXTURE, uv);
	c.rgb *= 0.9 + 0.1 * sin(TIME * 9.0 + uv.y * 6.0) * sin(TIME * 5.3);
	COLOR = c * COLOR;
}"""
const TEXT := Color(0.96, 0.86, 0.72)
const EMBER := Color(1, 0.5, 0.2)

var _data := {}
var _end := {}                     # Ergebnis des gerade beendeten Laufs: title, text, won
var _art: Control                  # Bild (mittig, so hoch wie der Bildschirm)
var _layers: Array = []
var _edges: Array = []
var _backdrop: TextureRect         # derselbe Himmel dunkel über den ganzen Bildschirm (Breitbild)
var _embers: CPUParticles2D
var _title: Label
var _glow: TextureRect
var _result_box: PanelContainer
var _result: VBoxContainer         # Ergebnis nach Sieg/Niederlage
var _btns: VBoxContainer
var _dim: ColorRect                # Unterseite „New Run“: Bild abgedunkelt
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
	_backdrop = TextureRect.new()
	_backdrop.texture = load("res://assets/ui/menue/himmel.jpg")
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.modulate = Color(0.12, 0.11, 0.1)
	add_child(_backdrop)
	_art = Control.new()
	_art.clip_contents = true
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	for l in LAYERS:
		var t := TextureRect.new()
		t.texture = load("res://assets/ui/menue/" + l[0])
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if l[0] == "feuer.png":
			var m := ShaderMaterial.new()
			m.shader = Shader.new()
			m.shader.code = FIRE_SHADER
			t.material = m
		_art.add_child(t)
		_layers.append(t)
		if l[0] == "feuer.png":   # Glut steigt aus dem Feuer auf, vor dem Wächter
			_embers = _make_embers()
			_art.add_child(_embers)
	_glow = TextureRect.new()   # weicher Glutschein hinter dem Titel
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 0.4, 0.1, 0.4))
	g.gradient.set_color(1, Color(1, 0.3, 0.05, 0.0))
	_glow.texture = g
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glow)
	for side in 2:   # Breitbild: Bildränder links und rechts laufen ins Dunkel aus
		var e := TextureRect.new()
		var gt := GradientTexture2D.new()
		gt.gradient = Gradient.new()
		gt.gradient.set_color(0, Color(0, 0, 0, 0.88 if side == 0 else 0.0))
		gt.gradient.set_color(1, Color(0, 0, 0, 0.0 if side == 0 else 0.88))
		e.texture = gt
		e.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.add_child(e)
		_edges.append(e)
	_title = UiStyle.label("ASHEN", 80, TEXT)
	_title.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.01))
	add_child(_title)
	_result_box = PanelContainer.new()   # Ergebnis auf dunklem Grund über dem Runenkreis
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.01, 0.01, 0.72)
	sb.border_color = Color(EMBER, 0.4)
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.set_content_margin_all(14)
	_result_box.add_theme_stylebox_override("panel", sb)
	_result_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_result_box)
	_result = VBoxContainer.new()
	_result.add_theme_constant_override("separation", 4)
	_result_box.add_child(_result)
	_btns = VBoxContainer.new()
	_btns.add_theme_constant_override("separation", 10)
	_btns.alignment = BoxContainer.ALIGNMENT_END
	add_child(_btns)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.78)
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
	_animate()
	_show(true)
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
	p.amount = 70
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0.1, -1)
	p.spread = 25.0
	p.gravity = Vector2(8, -20)
	p.initial_velocity_min = 40.0
	p.initial_velocity_max = 110.0
	p.scale_amount_min = 1.5
	p.scale_amount_max = 4.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.85, 0.5, 0.0))
	ramp.add_point(0.1, Color(1, 0.7, 0.3, 1.0))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.9, 0.2, 0.05, 0.0))
	p.color_ramp = ramp
	return p


## Bewegung: Himmel atmet langsam, Runenkreis pulsiert, Wächter tritt beim Öffnen aus dem Dunkel.
func _animate() -> void:
	var sky: TextureRect = _layers[0]
	var tw := create_tween().set_loops()
	tw.tween_property(sky, "scale", Vector2(1.04, 1.04), 14.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(sky, "scale", Vector2.ONE, 14.0).set_trans(Tween.TRANS_SINE)
	var ring: TextureRect = _layers[1]
	ring.modulate = Color(1, 1, 1, 0)
	var tr := create_tween()
	tr.tween_interval(0.8)
	tr.tween_property(ring, "modulate", Color(1, 1, 1, 1), 1.6)
	tr.tween_callback(func():
		var p := create_tween().set_loops()
		p.tween_property(ring, "modulate", Color(1.35, 1.15, 1.1, 1), 2.2).set_trans(Tween.TRANS_SINE)
		p.tween_property(ring, "modulate", Color(0.8, 0.8, 0.8, 0.85), 2.2).set_trans(Tween.TRANS_SINE))
	_art.modulate = Color(0, 0, 0, 1)
	create_tween().tween_property(_art, "modulate", Color.WHITE, 1.8)


## Alles nach der Bildschirmgröße: Bild so hoch wie der Bildschirm (am Handy-Hochformat links/rechts etwas
## abgeschnitten), Schrift und Knöpfe im Verhältnis zum Bild.
func _layout() -> void:
	var vp := size
	var k := vp.y / ART_SIZE.y
	var w := ART_SIZE.x * k
	_art.position = Vector2((vp.x - w) * 0.5, 0)
	_art.size = Vector2(w, vp.y)
	for i in LAYERS.size():
		var r: Rect2 = LAYERS[i][1]
		_layers[i].position = r.position * k
		_layers[i].size = r.size * k
		_layers[i].pivot_offset = r.size * k * 0.5
	for i in 2:
		_edges[i].visible = vp.x > w
		_edges[i].size = Vector2(w * 0.16, vp.y)
		_edges[i].position = Vector2(0.0 if i == 0 else w * 0.84, 0)
	_embers.position = Vector2(704, 2150) * k
	_embers.emission_rect_extents = Vector2(260, 40) * k
	_embers.scale = Vector2.ONE * maxf(k * 1.6, 0.4)
	var col := minf(w, vp.x)   # sichtbare Bildbreite
	_title.add_theme_font_size_override("font_size", int(col * 0.21))
	_title.position = Vector2((vp.x - col) * 0.5, vp.y * 0.005 + UiStyle.safe_top(get_viewport()))
	_title.size = Vector2(col, 0)
	_title.add_theme_constant_override("outline_size", int(col * 0.012))
	_glow.size = Vector2(col * 1.1, col * 0.42)
	_glow.position = Vector2((vp.x - _glow.size.x) * 0.5, _title.position.y + col * 0.13 - _glow.size.y * 0.5)
	var bw := col * 0.74
	_btns.position = Vector2((vp.x - bw) * 0.5, vp.y * 0.77)
	_btns.size = Vector2(bw, vp.y * 0.21)
	for c in _btns.get_children():
		if c is Button:
			c.add_theme_font_size_override("font_size", int(col * 0.062))
			c.custom_minimum_size.y = col * 0.13
		elif c is Label:
			c.add_theme_font_size_override("font_size", int(col * 0.03))
	_result_box.position = Vector2((vp.x - bw) * 0.5, vp.y * 0.13)
	_result_box.size = Vector2(bw, 0)
	for c in _result.get_children():
		c.add_theme_font_size_override("font_size", int(col * c.get_meta("rel", 0.035)))
	await get_tree().process_frame   # umgebrochene Texte kennen ihre Höhe erst nach der Breite
	_result_box.size = Vector2(bw, _result_box.get_combined_minimum_size().y)


## Knopf im Bild: dunkler Streifen mit feiner Glutkante, beim Drüberfahren glüht er auf.
func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = {"normal": Color(0.03, 0.02, 0.02, 0.6), "hover": Color(0.2, 0.07, 0.02, 0.75),
				"pressed": Color(0.35, 0.1, 0.02, 0.85)}[st]
		sb.border_color = Color(EMBER, 0.35 if st == "normal" else 0.9)
		sb.border_width_top = 1
		sb.border_width_bottom = 1
		sb.shadow_color = Color(EMBER, 0.0 if st == "normal" else 0.3)
		sb.shadow_size = 10
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 0.8, 0.5))
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.pressed.connect(func(): Sfx.play("pickup"); cb.call())
	return b


func _small(text: String, col: Color, rel := 0.03) -> Label:
	var l := UiStyle.label(text, 16, col)
	l.set_meta("rel", rel)
	return l


## Unterseite (New Run) über dem abgedunkelten Bild öffnen.
func _clear() -> void:
	for c in _box.get_children():
		c.queue_free()
	_set_sub(true)


func _set_sub(on: bool) -> void:
	_dim.visible = on
	_scroll.visible = on
	_title.visible = not on
	_glow.visible = not on
	_btns.visible = not on
	_result_box.visible = not on and not _end.is_empty()


func _main() -> void:
	_set_sub(false)
	for c in _btns.get_children() + _result.get_children():
		c.queue_free()
	if not _end.is_empty():   # Ergebnis des Laufs, der gerade zu Ende ging
		var won: bool = _end["won"]
		_result.add_child(_small("VICTORY" if won else "DEFEAT", Color(1, 0.8, 0.4) if won else Color(1, 0.35, 0.25), 0.05))
		_result.add_child(_small(_end["title"], TEXT, 0.06))
		_result.add_child(_small(_end["text"], Color(1, 1, 1, 0.8), 0.032))
	if not _data.is_empty():
		_btns.add_child(_button("Continue", _continue))
		_btns.add_child(_small(save_game.summary(_data), Color(1, 1, 1, 0.6)))
	_btns.add_child(_button("New Run", _new_run))
	var e: Dictionary = save_game.erbe()
	var runs := int(e.get("runs", 0))
	var line := "Legacy: %d ash · %d run%s · best: %d nights" % [int(e.get("asche", 0)), runs, "" if runs == 1 else "s",
			int(e.get("best", 0))] if int(e.get("runs", 0)) > 0 else ""
	if not _data.is_empty():
		line += ("\n" if line != "" else "") + "a new run deletes the saved game"
	if line != "":
		_btns.add_child(_small(line, Color(0.85, 0.8, 0.75, 0.65)))
	if _end.is_empty() and OS.has_feature("web"):
		var timing := _small("", Color(1, 1, 1, 0.3), 0.022)
		_btns.add_child(timing)
		_show_load_time(timing)
	UiStyle.pass_touch(_btns)
	_layout.call_deferred()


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
	_art.modulate = Color(0, 0, 0, 1)   # Bild blendet langsam auf
	create_tween().tween_property(_art, "modulate", Color.WHITE, 2.5)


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
	var e: Dictionary = save_game.erbe()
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
	var e: Dictionary = save_game.erbe()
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
	_locked(Run.ORIGINS, open, ash)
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
	_locked(Run.LAGEN, open, ash)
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
	UiStyle.pass_touch(_box)


## Knöpfe „Freischalten“ für Herkünfte bzw. Lagen, die noch nicht offen sind.
func _locked(defs: Dictionary, open: Array, ash: int) -> void:
	for id in defs:
		if open.has(id):
			continue
		var o: Dictionary = defs[id]
		var b := UiStyle.button("Unlock: %s (%d ash)\n%s" % [o["name"], o["price"], o["text"]],
				Color(0.75, 0.7, 0.6), 19, Vector2(0, 74))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = ash < int(o["price"])
		b.pressed.connect(func(): _unlock(id, defs))
		_box.add_child(b)


func _unlock(id: String, defs: Dictionary) -> void:
	var e: Dictionary = save_game.erbe()
	var price := int(defs[id]["price"])
	if int(e.get("asche", 0)) < price:
		return
	e["asche"] = int(e["asche"]) - price
	e["open"] = Array(e.get("open", [])) + [id]
	save_game.erbe_write(e)
	if defs == Run.ORIGINS:
		_offer.append(id)
		_pick = id
	else:
		_lage = id
	Sfx.play("pickup")
	_run_screen()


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
	label.text = "Start %.1f s: download %.1f s (%s) · engine %.1f s · game %.1f s" % [total, dl,
			"Memory" if float(r[2]) < 100 else "%d MB" % int(float(r[2]) / 1024), maxf(total - dl - game, 0), game]
