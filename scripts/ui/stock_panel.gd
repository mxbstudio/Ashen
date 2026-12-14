## Lager (Etappe 2 der Mauer): alle Güter mit Menge, nach Gruppen. Knopf „Lager“ oben links (Taste L).
## Zeigt nur Güter, die es gibt oder die schon in der aktuellen Ausbaustufe eine Rolle spielen.
## Pausiert das Spiel, solange es offen ist.
extends Control

@export var player: Node3D
@export var fortress: Node3D
@export var touch_controls: Control


var _open_button: Button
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
	_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_box)
	var done := UiStyle.button("Fertig", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
	done.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	done.offset_left = 24
	done.offset_right = -24
	UiStyle.keep_in_column(done, 24)
	done.offset_top = -130
	done.offset_bottom = -30
	done.pressed.connect(close)
	add_child(done)
	_open_button = UiStyle.button("Lager" + UiStyle.key_hint("L"), Color(0.9, 0.8, 0.5), 18, Vector2(130, 54))
	_open_button.add_to_group("touch_blockers")
	_open_button.pressed.connect(open)
	_open_button.visible = false
	add_sibling.call_deferred(_open_button)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var show: bool = player.is_alive() and not visible and not get_tree().paused
	if _open_button.visible != show:
		_open_button.visible = show
	UiStyle.place_in_row(_open_button, 2)


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	_rebuild()


func close() -> void:
	visible = false
	get_tree().paused = false


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	_box.add_child(UiStyle.label("Lager", 40, Color(1, 0.85, 0.5)))
	for g in Goods.GROUPS:
		var rows := []
		for id in Goods.in_group(g):
			var n: float = fortress.amount(id)
			if id == "boegen":
				n = fortress.bows_total()
			if n <= 0.0 and not fortress.good_known(id):
				continue
			rows.append([id, n])
		if rows.is_empty():
			continue
		var h := UiStyle.label(g, 30, Color(1, 0.75, 0.4))
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_box.add_child(h)
		for r in rows:
			_box.add_child(_row(r[0], r[1]))
	_animal_rows()
	# Etappe 9: Vielfalt, Kleidung, Kirche – was die Stimmung hebt
	var mood := ["Abwechslung im Schnitt %.1f/%d (ab %d Sorten etwas mehr Energie)" % [
			fortress.diet_average(), Config.diet_meals, Config.diet_free + 1]]
	if fortress.clothed["stoff"] or fortress.clothed["leder"]:
		mood.append("gut gekleidet: %s" % " und ".join((["Stoff"] if fortress.clothed["stoff"] else [])
				+ (["Leder"] if fortress.clothed["leder"] else [])))
	if fortress.church_mood() > 0.0:
		mood.append("Kirche +%d" % roundi(fortress.church_mood()))
	if fortress.feast_t > 0.0:
		mood.append("Dorffest +%d (noch %.1f Tage)" % [int(Config.feast_mood), fortress.feast_t / Config.day_length])
	_box.add_child(UiStyle.label(" · ".join(mood), 22, Color(1.0, 0.9, 0.7, 0.85)))
	_feast_row()
	var away: Dictionary = fortress.goods_outside_stock()
	if not away.is_empty():
		var parts := []
		for g in away:
			parts.append("%d %s" % [int(away[g]), Goods.name_of(g)])
		_box.add_child(UiStyle.label("Noch nicht am Lagerplatz (an Gebäuden oder unterwegs): " + ", ".join(parts),
				22, Color(0.8, 0.9, 1.0, 0.8)))
	if fortress.arrows_lying() > 0:
		_box.add_child(UiStyle.label("Pfeile am Boden: %d – Bewohner sammeln sie bei Tag ein" % fortress.arrows_lying(),
				22, Color(0.8, 0.9, 1.0, 0.8)))
	var carriers := 0
	for r in fortress.residents:
		if r.is_carrying():
			carriers += 1
	_box.add_child(UiStyle.label("Träger unterwegs: %d" % carriers, 22, Color(0.8, 0.9, 1.0, 0.8)))
	_box.add_child(UiStyle.label("Gegessen wird zuerst, was schnell verdirbt – Getreide zuletzt. Fleisch, Milch, Fisch und Obst verderben langsam. "
			+ "Ohne Werkzeug geht jede Arbeit nur halb so schnell.", 20, Color(1, 1, 1, 0.55)))
	UiStyle.pass_touch(_box)


## Dorffest (Stufe 8): mit Festplatz kann Max ein Fest ansetzen – gefeiert wird in der nächsten Freizeit.
func _feast_row() -> void:
	if not fortress.has_built("festground"):
		return
	var why: String = fortress.feast_blocker()
	var b := UiStyle.button("Dorffest ansetzen\n%d Nahrung + %d Bier → Stimmung +%d für %s Tage" % [Config.feast_food,
			Config.feast_beer, int(Config.feast_mood), str(Config.feast_days)], Color(0.95, 0.8, 0.55), 21, Vector2(0, 84))
	b.disabled = why != ""
	b.pressed.connect(func():
		fortress.plan_feast()
		_rebuild())
	_box.add_child(b)
	if why != "":
		_box.add_child(UiStyle.label(why, 20, Color(1, 1, 1, 0.55)))


## Tiere (Etappe 7): wie viele, wie viele im Stall – und Schlachten (gibt Fleisch, fehlt aber später bei der Zucht).
func _animal_rows() -> void:
	var stalls: Array = fortress.SEARCH_NAMES.keys().filter(func(k): return fortress.search_blocked(k) != "kein Stall")
	if fortress.herd_total() <= 0 and stalls.is_empty():
		return
	var h := UiStyle.label("Tiere", 30, Color(1, 0.75, 0.4))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h)
	var inside: Dictionary = fortress.housed()
	for sp in ["ochse", "kuh", "schwein", "huhn", "schaf"]:
		var n: int = fortress.herd.get(sp, 0)
		if n <= 0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var st: int = inside.get(sp, 0)
		var where := "alle im Stall" if st >= n else ("%d im Stall, %d grasen im Hain" % [st, n - st] if st > 0 else "grasen im Hain (kein Stall)")
		var l := UiStyle.label("%d %s\n(%s)" % [n, fortress.animal_name(sp, n), where], 22)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := UiStyle.button("Schlachten\n+%d Fleisch" % fortress.meat_of(sp) if fortress.can_slaughter(sp)
				else "Zuchtpaar\nbleibt", Color(1, 0.55, 0.45), 19, Vector2(170, 70))
		b.disabled = not fortress.can_slaughter(sp)
		b.pressed.connect(func():
			fortress.slaughter(sp)
			_rebuild())
		row.add_child(b)
		_box.add_child(row)
	for k in stalls:   # 57. Chat (Max): ein Arbeiter zieht los und bringt Tiere mit
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var why: String = fortress.search_blocked(k)
		var l := UiStyle.label("%s suchen (ca. %d Min., draußen)%s" % [fortress.SEARCH_NAMES[k],
				roundi(Config.animal_search_seconds / 60.0), "" if why == "" else "\n" + why], 22)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := UiStyle.button("Suchen", Color(0.6, 0.9, 0.6), 19, Vector2(170, 70))
		b.disabled = why != ""
		b.pressed.connect(func():
			fortress.send_search(k)
			_rebuild())
		row.add_child(b)
		_box.add_child(row)
	var tip := "Tiere als Reserve: Schlachten hilft jetzt, fehlt später bei der Zucht. Überzählige Tiere schlachten die Ställe selbst."
	_box.add_child(UiStyle.label(tip, 20, Color(1, 1, 1, 0.55)))


func _row(id: String, n: float) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var dot := ColorRect.new()
	dot.color = Goods.color_of(id)
	dot.custom_minimum_size = Vector2(22, 22)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)
	var name := UiStyle.label(Goods.name_of(id) + _note(id), 24)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var col := Color(1, 0.9, 0.6) if n > 0.0 else Color(1, 1, 1, 0.35)
	var val := UiStyle.label(_amount_text(id, n), 26, col)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.custom_minimum_size = Vector2(150, 0)
	row.add_child(val)
	return row


func _amount_text(id: String, n: float) -> String:
	match id:
		"holz": return "%d / %d" % [int(n), fortress.wood_cap()]
		"stein": return "%d / %d" % [int(n), fortress.stone_cap()]
	return str(int(n))


func _note(id: String) -> String:
	if id == "werkzeug" and fortress.amount("werkzeug") > 0.0:
		return "\n(nächstes zu %d %% abgenutzt)" % roundi(fortress.tool_wear * 100.0)
	if id == "getreide":
		return "\n(roh nicht essbar – die Kochstelle macht Brei · Essen gesamt %d)" % int(fortress.food)
	return ""
