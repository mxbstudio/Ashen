## Startfenster: Gibt es einen Spielstand, fragt es "Weiterspielen" oder "Neuer Lauf".
## Neuer Lauf (16.12.): Herkunft wählen, Glut-Grad (Flüche), Herkünfte mit Erbe-Asche freischalten.
## Erst nach der Wahl wird automatisch gespeichert.
extends Control

@export var save_game: Node
@export var touch_controls: Control

var _data := {}
var _box: VBoxContainer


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
	visible = true
	get_tree().paused = true
	# 16.12.: Ein Lauf mit eigener Lage baut die Welt neu – dafür wird die Szene neu geladen, danach geht es hier weiter
	if Run.pending == "start":
		Run.pending = ""
		Run.apply_start(save_game.fortress, save_game.player)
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
					"Das Dorf steht jetzt in Waben – der alte Spielstand passt nicht mehr, das Spiel beginnt neu."))
		_new_run()
		return
	_box.add_child(UiStyle.label("Aschen", 56, Color(1, 0.7, 0.35)))
	_box.add_child(UiStyle.label("Gespeicherter Stand:\n" + save_game.summary(_data), 26, Color(1, 1, 1, 0.85)))
	var go := UiStyle.button("Weiterspielen", Color(0.5, 0.9, 0.5), 34, Vector2(0, 110))
	go.pressed.connect(_continue)
	_box.add_child(go)
	var timing := UiStyle.label("", 18, Color(1, 1, 1, 0.5))
	_box.add_child(timing)
	_show_load_time(timing)
	var fresh := UiStyle.button("Neuer Lauf\n(gespeicherter Stand wird gelöscht)", Color(1, 0.6, 0.4), 24, Vector2(0, 110))
	fresh.pressed.connect(func(): save_game.delete_save(); _new_run())
	_box.add_child(fresh)
	UiStyle.pass_touch(_box)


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
	get_tree().call_group("hud", "toast", "Spielstand geladen (%.1f s)" % ((Time.get_ticks_msec() - t) / 1000.0))
	_close()


func _close() -> void:
	touch_controls.reset()
	visible = false
	get_tree().paused = false
	save_game.enabled = true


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
	for c in _box.get_children():
		c.queue_free()
	var e: Dictionary = save_game.erbe()
	var ash := int(e.get("asche", 0))
	_box.add_child(UiStyle.label("Neuer Lauf", 52, Color(1, 0.7, 0.35)))
	_box.add_child(UiStyle.label("Erbe: %d Asche · %d Läufe · beste: %d Nächte" % [ash, int(e.get("runs", 0)),
			int(e.get("best", 0))], 22, Color(0.8, 0.8, 0.78)))
	_box.add_child(UiStyle.label("Wer kommt mit dir durchs Tor?", 28, Color(1, 0.85, 0.6)))
	for id in _offer:
		var o: Dictionary = Run.ORIGINS[id]
		var b := UiStyle.button(("▶ " if id == _pick else "") + o["name"] + "\n" + o["text"],
				Color(0.55, 0.95, 0.55) if id == _pick else Color(0.8, 0.8, 0.8), 21, Vector2(0, 80))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func(): _pick = id; _run_screen())
		_box.add_child(b)
	var open: Array = OPEN + Array(e.get("open", []))
	_locked(Run.ORIGINS, open, ash)
	_box.add_child(UiStyle.label("Wo schlagt ihr das Lager auf?", 28, Color(1, 0.85, 0.6)))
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
	row.add_child(UiStyle.label("Glut-Grad %d\n+%d %% Erbe" % [_glut, roundi(Config.glut_bonus * _glut * 100)], 24,
			Color(1, 0.55, 0.3) if _glut > 0 else Color(1, 1, 1, 0.8)))
	var plus := UiStyle.button("+", Color(1, 0.7, 0.4), 34, Vector2(90, 80))
	plus.disabled = _glut >= Run.GLUT_MAX
	plus.pressed.connect(func(): _glut += 1; _run_screen())
	row.add_child(plus)
	_box.add_child(row)
	var lines := []
	for i in _glut:
		var c: Dictionary = Run.CURSES[_curse_order[i]]
		lines.append("%s: %s" % [c["name"], c["text"]])
	_box.add_child(UiStyle.label("\n".join(lines) if _glut > 0 else "keine Flüche", 20, Color(1, 0.6, 0.45, 0.9)))
	_box.add_child(UiStyle.label("%d Nächte – in Nacht %d und %d kommt ein Boss, in der letzten der Avatar." % [
			Config.nights_to_win, Config.boss_night_every, Config.boss_night_every * 2], 18, Color(1, 1, 1, 0.55)))
	var go := UiStyle.button("Durch das Tor", Color(0.5, 0.9, 0.5), 34, Vector2(0, 110))
	go.pressed.connect(_start_run)
	_box.add_child(go)
	UiStyle.pass_touch(_box)


## Knöpfe „Freischalten“ für Herkünfte bzw. Lagen, die noch nicht offen sind.
func _locked(defs: Dictionary, open: Array, ash: int) -> void:
	for id in defs:
		if open.has(id):
			continue
		var o: Dictionary = defs[id]
		var b := UiStyle.button("Freischalten: %s (%d Asche)\n%s" % [o["name"], o["price"], o["text"]],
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
	label.text = "Start %.1f s: Download %.1f s (%s) · Engine %.1f s · Spiel %.1f s" % [total, dl,
			"Speicher" if float(r[2]) < 100 else "%d MB" % int(float(r[2]) / 1024), maxf(total - dl - game, 0), game]
