## Hauptmenü (17.12., Max): hier landet man beim Start und nach Sieg/Niederlage. Das Spiel steht still dahinter,
## abgedunkelt, mit aufsteigender Glut. „Continue“ (wenn es einen Spielstand gibt), „New Run“ (Herkunft, Lage,
## Glut-Grad wählen, Herkünfte mit Erbe-Asche freischalten), darunter das Erbe. Nach dem Ende steht oben das Ergebnis.
## Erst nach der Wahl wird automatisch gespeichert.
extends Control

@export var save_game: Node
@export var touch_controls: Control

var _data := {}
var _box: VBoxContainer
var _end := {}                     # Ergebnis des gerade beendeten Laufs: title, text, won
var _embers: CPUParticles2D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	visible = false
	var vignette := TextureRect.new()   # Mitte lässt das Lager durchscheinen, Ränder fast schwarz
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.45)
	g.fill_to = Vector2(1.1, 1.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.02, 0.01, 0.01, 0.45))
	g.gradient.set_color(1, Color(0, 0, 0, 0.97))
	vignette.texture = g
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vignette)
	_embers = CPUParticles2D.new()      # Glut steigt vom unteren Rand auf
	_embers.amount = 90
	_embers.lifetime = 7.0
	_embers.preprocess = 7.0
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.direction = Vector2(0.15, -1)
	_embers.spread = 18.0
	_embers.gravity = Vector2(6, -14)
	_embers.initial_velocity_min = 25.0
	_embers.initial_velocity_max = 70.0
	_embers.scale_amount_min = 3.0
	_embers.scale_amount_max = 7.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.75, 0.35, 0.0))
	ramp.add_point(0.15, Color(1, 0.6, 0.25, 0.9))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.8, 0.2, 0.05, 0.0))
	_embers.color_ramp = ramp
	add_child(_embers)
	get_viewport().size_changed.connect(_place_embers)
	_place_embers()
	var scroll := ScrollContainer.new()   # 16.12.: Startfenster „Neuer Lauf“ ist am Handy länger als der Bildschirm
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiStyle.keep_in_column(scroll, 40)
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 22)
	scroll.add_child(_box)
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


func _place_embers() -> void:
	var vp := get_viewport_rect().size
	_embers.position = Vector2(vp.x * 0.5, vp.y + 10.0)
	_embers.emission_rect_extents = Vector2(vp.x * 0.5, 10.0)


func _clear() -> void:
	for c in _box.get_children():
		c.queue_free()


func _main() -> void:
	_clear()
	if not _end.is_empty():   # Ergebnis des Laufs, der gerade zu Ende ging
		var won: bool = _end["won"]
		_box.add_child(UiStyle.label("VICTORY" if won else "DEFEAT", 26,
				Color(1, 0.8, 0.4) if won else Color(0.85, 0.3, 0.25)))
		_box.add_child(UiStyle.label(_end["title"], 40, Color(1, 0.6, 0.35)))
		_box.add_child(UiStyle.label(_end["text"], 22, Color(1, 1, 1, 0.75)))
		_box.add_child(_spacer(20))
	var title := UiStyle.label("ASHEN", 140 if _end.is_empty() else 72, Color(1, 0.72, 0.4))
	title.add_theme_color_override("font_shadow_color", Color(1, 0.35, 0.05, 0.45))
	title.add_theme_constant_override("shadow_outline_size", 28)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 0)
	_box.add_child(title)
	if _end.is_empty():
		_box.add_child(UiStyle.label("Keep the fire burning.", 24, Color(1, 0.85, 0.65, 0.7)))
		_box.add_child(_spacer(40))
	if not _data.is_empty():
		var go := UiStyle.button("Continue", Color(0.5, 0.9, 0.5), 34, Vector2(0, 100))
		go.pressed.connect(_continue)
		_box.add_child(go)
		_box.add_child(UiStyle.label(save_game.summary(_data), 18, Color(1, 1, 1, 0.6)))
	var fresh := UiStyle.button("New Run", Color(1, 0.6, 0.4), 34, Vector2(0, 100))
	fresh.pressed.connect(_new_run)
	_box.add_child(fresh)
	if not _data.is_empty():
		_box.add_child(UiStyle.label("(a new run deletes the saved game)", 16, Color(1, 0.6, 0.4, 0.6)))
	var e: Dictionary = save_game.erbe()
	if int(e.get("runs", 0)) > 0:
		_box.add_child(_spacer(20))
		_box.add_child(UiStyle.label("Legacy: %d ash · %d runs · best: %d nights" % [int(e.get("asche", 0)),
				int(e.get("runs", 0)), int(e.get("best", 0))], 20, Color(0.8, 0.8, 0.78, 0.8)))
	if _end.is_empty():
		var timing := UiStyle.label("", 14, Color(1, 1, 1, 0.35))
		_box.add_child(timing)
		_show_load_time(timing)
	UiStyle.pass_touch(_box)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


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
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 1.2)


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


## Menü offen: Spiel steht, die Bedienung des Spiels (eigene Ebene UI) ist ausgeblendet.
func _show(on: bool) -> void:
	visible = on
	get_tree().paused = on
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
