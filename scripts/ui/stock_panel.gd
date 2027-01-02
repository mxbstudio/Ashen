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
	UiStyle.backdrop(self)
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
	UiStyle.foot(self, close)
	_open_button = UiStyle.icon_button("storage", "Storage" + UiStyle.key_hint("L"))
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
	_box.add_child(UiStyle.label("Storage", 44, Color(1, 0.85, 0.6)))
	_council()
	_trader()
	for g in Goods.GROUPS:
		var rows := []
		for id in Goods.in_group(g):
			var n: float = fortress.amount(id)
			if id == "boegen":
				n = fortress.defense.bows_total()
			if n <= 0.0 and not fortress.good_known(id):
				continue
			rows.append([id, n])
		if rows.is_empty():
			continue
		_box.add_child(UiStyle.section(g))
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		_box.add_child(grid)
		for r in rows:
			grid.add_child(_tile(r[0], r[1]))
	var hints := []
	if fortress.good_known("getreide"):
		hints.append("Raw grain isn't edible – the Cookfire makes porridge. Food in total: %d" % int(fortress.food))
	if fortress.amount("werkzeug") > 0.0:
		hints.append("The tools in use are %d %% worn" % roundi(fortress.crafting.tool_wear * 100.0))
	if not hints.is_empty():
		_box.add_child(UiStyle.label(". ".join(hints) + ".", 20, Color(UiStyle.BONE, 0.65)))
	_animal_rows()
	# Etappe 9: Vielfalt, Kleidung, Kirche – was die Stimmung hebt
	var mood := ["Variety on average %.1f/%d (from %d kinds a little more energy)" % [
			fortress.life.diet_average(), Config.diet_meals, Config.diet_free + 1]]
	if fortress.clothed["stoff"] or fortress.clothed["leder"]:
		mood.append("well dressed: %s" % " and ".join((["Cloth"] if fortress.clothed["stoff"] else [])
				+ (["Leather"] if fortress.clothed["leder"] else [])))
	if fortress.life.church_mood() > 0.0:
		mood.append("Altar +%d" % roundi(fortress.life.church_mood()))
	if fortress.life.feast_t > 0.0:
		mood.append("Village feast +%d (%.1f days left)" % [int(Config.feast_mood), fortress.life.feast_t / Config.day_length])
	_box.add_child(UiStyle.label(" · ".join(mood), 22, Color(1.0, 0.9, 0.7, 0.85)))
	var away: Dictionary = fortress.transport.goods_outside_stock()
	if not away.is_empty():
		var parts := []
		for g in away:
			parts.append("%d %s" % [int(away[g]), Goods.name_of(g)])
		_box.add_child(UiStyle.label("Not yet at the stockpile (at buildings or on the way): " + ", ".join(parts),
				22, Color(0.8, 0.9, 1.0, 0.8)))
	if fortress.defense.arrows_lying() > 0:
		_box.add_child(UiStyle.label("Arrows on the ground: %d – residents collect them by day" % fortress.defense.arrows_lying(),
				22, Color(0.8, 0.9, 1.0, 0.8)))
	var carriers := 0
	for r in fortress.residents:
		if r.haul.is_carrying():
			carriers += 1
	_box.add_child(UiStyle.label("Carriers on the way: %d" % carriers, 22, Color(0.8, 0.9, 1.0, 0.8)))
	_box.add_child(UiStyle.label("What spoils fast is eaten first – grain last. Meat, milk, fish and fruit spoil slowly. "
			+ "Without tools, all work goes only half as fast.", 20, Color(1, 1, 1, 0.55)))
	UiStyle.pass_touch(_box)


## 19.12.: Schalter „Village council“ – Aus · Vorschläge · Selbst (antippen schaltet weiter).
func _council() -> void:
	var c: Node = fortress.council
	var e: Node3D = c.elder()
	var b := UiStyle.button("Village council: %s" % c.MODE_NAMES[c.mode], Color(0.9, 0.8, 0.5), 24, Vector2(0, 64))
	b.pressed.connect(func(): c.mode = (c.mode + 1) % 3; _rebuild())
	_box.add_child(b)
	var txt: String = ["The council stays silent. You decide what is built.",
			"The council proposes what to build. You decide.",
			"The council builds on its own whenever there is enough material."][c.mode]
	if e:
		txt += " Elder: %s." % e.res_name
	elif c.mode != c.Mode.OFF:
		txt = "No one here is wise enough to lead the council. It rests until a wise soul arrives or a child grows into one."
	_box.add_child(UiStyle.label(txt, 20, Color(1, 1, 1, 0.6)))


## Händler (59. Chat): solange er am Lagerplatz steht, oben im Lager seine Angebote.
func _trader() -> void:
	var t: Node3D = fortress.trader
	if not t.here:
		return
	var h := UiStyle.label("Trader at the stockpile (until end of work)", 30, Color(0.95, 0.8, 0.45))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h)
	for i in t.offers.size():
		var o: Dictionary = t.offers[i]
		var why: String = t.blocker(o)
		var btn := UiStyle.button("%s%s" % [t.offer_text(o), ("   (%d× left)" % o["left"]) if why == "" else "\n" + why],
				Color(0.95, 0.8, 0.45), 22, Vector2(0, 66))
		btn.disabled = why != ""
		btn.pressed.connect(func(): t.trade(i); _rebuild())
		_box.add_child(btn)


## Tiere (Etappe 7): wie viele, wie viele im Stall. Schlachten und Tiere suchen: im Gebäude-Menü des Stalls (57. Chat).
func _animal_rows() -> void:
	if fortress.livestock.herd_total() <= 0:
		return
	_box.add_child(UiStyle.section("Animals"))
	var inside: Dictionary = fortress.livestock.housed()
	for sp in ["ochse", "kuh", "schwein", "huhn", "schaf"]:
		var n: int = fortress.livestock.herd.get(sp, 0)
		if n <= 0:
			continue
		var st: int = inside.get(sp, 0)
		var where := "all in the stall" if st >= n else ("%d in the stall, %d grazing in the grove" % [st, n - st] if st > 0 else "grazing in the grove (no stall)")
		var l := UiStyle.label("%d %s (%s)" % [n, fortress.livestock.animal_name(sp, n), where], 22)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_box.add_child(l)
	_box.add_child(UiStyle.label("Slaughter, breeding and searching for animals: “open” in front of the stall.", 20, Color(1, 1, 1, 0.55)))


## Eine Ware als Feld: Symbol, Menge groß unten rechts, darunter der Name. Was eine eigene Lagergrenze hat, mit Füllstand, Leeres blass.
func _tile(id: String, n: float) -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	var p := Panel.new()
	p.custom_minimum_size = Vector2(0, 112)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var i := UiStyle.icon(id, 62)
	i.set_anchors_preset(Control.PRESET_CENTER_TOP)
	i.position = Vector2(-31, 10)
	i.modulate.a = 1.0 if n > 0.0 else 0.3
	p.add_child(i)
	v.add_child(p)
	var full := n / _cap(id) if _cap(id) > 0 else 0.0
	p.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, p.size)
		p.draw_rect(r, Color(0.79, 0.66, 0.5, 0.28 if n > 0.0 else 0.1), false, 1.0)
		if full > 0.0:
			p.draw_rect(Rect2(0, r.size.y - 4, r.size.x * minf(full, 1.0), 4), UiStyle.EMBER)
		if n > 0.0:
			var f := p.get_theme_default_font()
			var at := Vector2(0, r.size.y - 12)
			p.draw_string_outline(f, at, _amount_text(id, n), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8, 28, 8, Color(0, 0, 0, 0.85))
			p.draw_string(f, at, _amount_text(id, n), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8, 28, Color(1, 0.93, 0.8)))
	v.add_child(UiStyle.label(Goods.name_of(id), 17, Color(UiStyle.BONE, 0.85 if n > 0.0 else 0.35)))
	return v


## Lagergrenze dieser Ware (0 = keine eigene).
func _cap(id: String) -> int:
	match id:
		"holz": return fortress.wood_cap()
		"stein": return fortress.stone_cap()
		"getreide": return fortress.grain_cap()
	return fortress.good_cap() if id in Transport.WARES else 0


func _amount_text(id: String, n: float) -> String:
	return "%d/%d" % [int(n), _cap(id)] if _cap(id) > 0 else str(int(n))
