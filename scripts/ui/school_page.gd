## Kampfschule als ganze Bildseite (17.12., Max: „mein Bild nehmen, wie es ist … in die vier Rahmen die Symbole und
## den Text“). Hintergrund = Max' Midjourney-Bild (assets/ui/kampfschule.jpg, KI-Text entfernt mit
## tools/ui/menue_vorlage.py); Titel, Texte und vier Form-Karten je Seite setzt das Spiel hinein. Antippen einer Karte:
## lernen, danach auf Stufe II/III heben. „‹ Building“ führt zum normalen Gebäude-Menü (Ausbau usw.).
extends Control

const BG := preload("res://assets/ui/kampfschule.jpg")
const SIZE := Vector2(1342, 3008)
## Lage der vier Kartenrahmen im Bild (Pixel)
const CARDS := [Rect2(81, 877, 540, 778), Rect2(714, 877, 540, 778), Rect2(81, 1741, 540, 778), Rect2(714, 1741, 540, 778)]
const PREV := Rect2(300, 2570, 260, 110)
const NEXT := Rect2(782, 2570, 260, 110)
const BACK := Rect2(40, 420, 400, 110)
const CLOSE := Rect2(1000, 420, 300, 110)
const UP := Rect2(460, 410, 520, 130)   # Ausbau der Kampfschule (20.12., Max: man fand ihn hinter „‹ Building“ nicht)
const GOLD := Color(0.96, 0.7, 0.45)
const DIM := Color(0.85, 0.75, 0.65, 0.75)

var panel: Control   # building_panel (Gebäude, Lager, Held)
var page := 0
var _cards: Array[FormCard] = []
var _o := Vector2.ZERO
var _s := 1.0
var _msg := ""       # kurze Meldung nach dem Antippen (z. B. was fehlt)
var _msg_ok := false


func _ready() -> void:
	top_level = true   # ganzer Bildschirm, unabhängig von der Größe des Gebäude-Menüs
	add_to_group("touch_blockers")   # sonst nimmt die Handy-Steuerung die Finger weg
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i in 4:
		var c := FormCard.make("ring", 1, Vector2.ZERO)
		c.bare = true
		add_child(c)
		_cards.append(c)
	get_viewport().size_changed.connect(_refresh)


func _forms() -> Array:
	return SkillData.FORMS.keys()


func _bar() -> Node:
	return panel.player.skill_bar


## Was ein Antippen der Karte tut: [Text, Kosten, Aktion oder null].
func _offer(f: String) -> Array:
	var bar := _bar()
	var b: Node3D = panel.b
	if not bar.bought_forms.has(f):
		if SkillData.FORMS[f][1] > b.level:
			return ["from Training Yard level %d" % SkillData.FORMS[f][1], {}, null]
		return ["Learn", Config.school_form_cost, func(): bar.bought_forms.append(f)]
	var lv: int = bar.form_level(f)
	if lv >= 3:
		return ["✓ learned, level III", {}, null]
	if lv == 2 and b.level < 2:
		return ["✓ learned · III from Training Yard level 2", {}, null]
	var cost := {}
	for g in Config.school_boost_cost:
		cost[g] = Config.school_boost_cost[g] * lv
	return ["Raise to " + SkillData.ROMAN[lv + 1], cost, func(): bar.form_levels[f] = lv + 1]


func _affordable(cost: Dictionary) -> bool:
	for g in cost:
		if panel.fortress.amount(g) < cost[g]:
			return false
	return true


func _refresh() -> void:
	if panel.b == null:
		return
	var vp := get_viewport_rect().size
	position = Vector2.ZERO
	size = vp
	var col := UiStyle.column(vp)
	_s = minf(col.size.x / SIZE.x, vp.y / SIZE.y)
	_o = Vector2(col.get_center().x - SIZE.x * _s / 2.0, (vp.y - SIZE.y * _s) / 2.0)
	var forms := _forms()
	page = clampi(page, 0, (forms.size() - 1) / 4)
	for i in 4:
		var k := page * 4 + i
		var c := _cards[i]
		c.visible = k < forms.size()
		if not c.visible:
			continue
		var f: String = forms[k]
		c.form = f
		c.level = _bar().form_level(f)
		c.users = SkillData.users_of(f)
		c.owned = c.users.filter(func(id): return _bar().levels.has(id))
		c.modulate.a = 1.0 if _offer(f)[2] != null or _bar().bought_forms.has(f) else 0.5
		c.position = _at(CARDS[i].position)
		c.size = CARDS[i].size * _s
		c.queue_redraw()
	queue_redraw()


func _at(p: Vector2) -> Vector2:
	return _o + p * _s


func _rect(r: Rect2) -> Rect2:
	return Rect2(_at(r.position), r.size * _s)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	draw_texture_rect(BG, _rect(Rect2(Vector2.ZERO, SIZE)), false)
	var b: Node3D = panel.b
	if b == null:
		return
	var font := get_theme_default_font()
	var fs := func(px: float) -> int: return maxi(8, int(px * _s))
	draw_string(font, _at(Vector2(40, 628)), b.display_name().to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs.call(56), GOLD)
	draw_string(font, _at(Vector2(900, 622)), "Level %d of %d" % [b.level, b.max_level()], HORIZONTAL_ALIGNMENT_RIGHT,
			390 * _s, fs.call(30), GOLD)
	draw_string(font, _at(Vector2(40, 700)), b.description(b.level), HORIZONTAL_ALIGNMENT_LEFT, 1260 * _s, fs.call(24), DIM)
	draw_string(font, _at(Vector2(40, 750)), "LEARN SHAPES", HORIZONTAL_ALIGNMENT_LEFT, -1, fs.call(36), GOLD)
	draw_multiline_string(font, _at(Vector2(40, 790)), "Every attack starts with one shape. Tap a card to learn it for every attack shown on it " +
			"(bright: your attacks), tap again to raise it. Hexes: yellow 25 %, orange 50 %, red 75 %, " +
			"purple 100 % damage.", HORIZONTAL_ALIGNMENT_LEFT, 1260 * _s, fs.call(23), 2, DIM)
	# Lagerbestand der Waren, die hier etwas kosten
	var goods := {}
	for g in Config.school_form_cost.keys() + Config.school_boost_cost.keys():
		goods[g] = "%d %s" % [int(panel.fortress.amount(g)), Goods.name_of(g)]
	draw_string(font, _at(Vector2(40, 862)), "In storage: " + " · ".join(goods.values()), HORIZONTAL_ALIGNMENT_LEFT,
			1260 * _s, fs.call(25), GOLD)
	if _msg != "":
		draw_string(font, _at(Vector2(40, 2708)), _msg, HORIZONTAL_ALIGNMENT_CENTER, 1260 * _s, fs.call(28),
				Color(0.62, 0.9, 0.62) if _msg_ok else Color(1, 0.45, 0.35))
	# Kosten unter jeder Karte
	var forms := _forms()
	for i in 4:
		var k := page * 4 + i
		if k >= forms.size():
			continue
		var o := _offer(forms[k])
		var parts: Array = o[1].keys().map(func(g): return "%d %s" % [o[1][g], Goods.name_of(g)])
		var line: String = o[0] + ("" if parts.is_empty() else " · " + ", ".join(parts))
		var ok: bool = o[2] != null and _affordable(o[1])
		var col := GOLD if ok else (Color(0.62, 0.9, 0.62) if o[0].begins_with("✓") else
				(Color(1, 0.45, 0.35) if o[2] != null else DIM))   # rot: zu wenig im Lager
		var r: Rect2 = CARDS[i]
		draw_string(font, _at(Vector2(r.position.x - 20, r.end.y + 50)), line, HORIZONTAL_ALIGNMENT_CENTER,
				(r.size.x + 40) * _s, fs.call(26), col)
	# Blättern, Zurück, Schließen
	var pages := (forms.size() + 3) / 4
	draw_string(font, _at(Vector2(PREV.end.x, 2640)), "%d / %d" % [page + 1, pages], HORIZONTAL_ALIGNMENT_CENTER,
			(NEXT.position.x - PREV.end.x) * _s, fs.call(40), GOLD)
	draw_string(font, _at(PREV.position + Vector2(0, 75)), "‹ PREV", HORIZONTAL_ALIGNMENT_CENTER, PREV.size.x * _s,
			fs.call(36), GOLD if page > 0 else DIM * Color(1, 1, 1, 0.4))
	draw_string(font, _at(NEXT.position + Vector2(0, 75)), "NEXT ›", HORIZONTAL_ALIGNMENT_CENTER, NEXT.size.x * _s,
			fs.call(36), GOLD if page < pages - 1 else DIM * Color(1, 1, 1, 0.4))
	draw_string(font, _at(BACK.position + Vector2(20, 70)), "‹ BUILDING", HORIZONTAL_ALIGNMENT_LEFT, -1, fs.call(34), GOLD)
	_draw_upgrade(font, b, fs)
	draw_string(font, _at(CLOSE.position + Vector2(0, 70)), "CLOSE ✕", HORIZONTAL_ALIGNMENT_RIGHT, CLOSE.size.x * _s - 20 * _s,
			fs.call(34), GOLD)


## Ausbau-Knopf oben zwischen „‹ Building“ und „Close“: Ziel-Stufe und Kosten, sonst was fehlt.
func _draw_upgrade(font: Font, b: Node3D, fs: Callable) -> void:
	var f: Node = panel.fortress
	var r := _rect(UP)
	var ok: bool = f.can_build(b)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.1, 0.06, 0.04, 0.85)
	box.border_color = GOLD if ok else DIM * Color(1, 1, 1, 0.5)
	box.set_border_width_all(maxi(1, int(3 * _s)))
	box.set_corner_radius_all(int(10 * _s))
	draw_style_box(box, r)
	var head := "UPGRADE TO LEVEL %d" % (b.level + 1) if b.can_improve() else "HIGHEST LEVEL"
	var line := ""
	if b.can_improve():
		var why: String = f.improve_blocker(b)
		line = f.improve_cost_text(b) if ok else (why if why != "" else
				"Not enough wood – %d stay for the fire" % Config.fire_wood_reserve)
	draw_string(font, r.position + Vector2(0, (58 if line != "" else 78) * _s), head, HORIZONTAL_ALIGNMENT_CENTER,
			r.size.x, fs.call(32), GOLD if ok else DIM)
	if line != "":
		draw_string(font, r.position + Vector2(10 * _s, 102 * _s), line, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 20 * _s,
				fs.call(25), DIM if ok else Color(1, 0.45, 0.35))


## Karte angetippt: kaufen, sonst sagen, was fehlt.
func _tap(f: String) -> void:
	var o := _offer(f)
	_msg_ok = false
	if o[2] == null:
		_msg = SkillData.form_name(f) + ": " + o[0]
	elif not _affordable(o[1]):
		var miss := []
		for g in o[1]:
			if panel.fortress.amount(g) < o[1][g]:
				miss.append("%d %s" % [ceili(o[1][g] - panel.fortress.amount(g)), Goods.name_of(g)])
		_msg = "Missing %s – bring it to the storehouse" % ", ".join(miss)
	else:
		for g in o[1]:
			panel.fortress.add_good(g, -o[1][g])
		o[2].call()
		Sfx.play("pickup")
		_msg_ok = true
		_msg = "Learned " + SkillData.form_name(f) if o[0] == "Learn" else \
				"%s is now level %s" % [SkillData.form_name(f), SkillData.ROMAN[_bar().form_level(f)]]


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	var p: Vector2 = e.position
	if _rect(CLOSE).has_point(p):
		panel.close()
	elif _rect(BACK).has_point(p):
		panel.show_sheet()
	elif _rect(UP).has_point(p) and panel.fortress.can_build(panel.b):
		panel.fortress.build(panel.b)
		Sfx.play("pickup")
	elif _rect(PREV).has_point(p) and page > 0:
		page -= 1
		_msg = ""
		Sfx.play("pickup")
	elif _rect(NEXT).has_point(p):
		page += 1
		_msg = ""
		Sfx.play("pickup")
	else:
		for i in 4:
			var k := page * 4 + i
			if k < _forms().size() and _rect(CARDS[i]).has_point(p):
				_tap(_forms()[k])
	_refresh()
