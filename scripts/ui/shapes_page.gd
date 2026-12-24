## Formen-Karten, zweimal dieselbe Seite (24.12., Max: Reichweiten waren zu stark, wenn man sie sofort hat):
##  - Legacy (Hauptmenü): mit Erbe-Asche freischalten, was es in einem Lauf höchstens gibt ("forms": {Form: Stufe}).
##  - Im Lauf (bar gesetzt, aus dem Leisten-Menü): Freigeschaltetes Stufe für Stufe mit Asche aus dem Lager kaufen.
## Jeder Lauf beginnt mit den Grundformen auf Stufe I. Ganze Bildseite
## (17.12., Max: „mein Bild nehmen, wie es ist“): Hintergrund = Max' Midjourney-Bild (assets/ui/kampfschule.jpg, KI-Text
## entfernt mit tools/ui/menue_vorlage.py); Titel, Texte und vier Form-Karten je Seite setzt das Spiel hinein.
## Antippen einer Karte: kaufen, danach auf Stufe II/III heben.
extends Control

const SaveGameScript := preload("res://scripts/save_game.gd")
const BG := preload("res://assets/ui/kampfschule.jpg")
const SIZE := Vector2(1342, 3008)
## Lage der vier Kartenrahmen im Bild (Pixel)
const CARDS := [Rect2(81, 877, 540, 778), Rect2(714, 877, 540, 778), Rect2(81, 1741, 540, 778), Rect2(714, 1741, 540, 778)]
const PREV := Rect2(300, 2570, 260, 110)
const NEXT := Rect2(782, 2570, 260, 110)
const BACK := Rect2(40, 420, 400, 110)
const GOLD := Color(0.96, 0.7, 0.45)
const DIM := Color(0.85, 0.75, 0.65, 0.75)

signal closed

var bar: Node        # Skill-Leiste des Laufs; null = Legacy
var page := 0
var _cards: Array[FormCard] = []
var _o := Vector2.ZERO
var _s := 1.0
var _msg := ""       # kurze Meldung nach dem Antippen (z. B. was fehlt)
var _msg_ok := false


func _ready() -> void:
	add_to_group("touch_blockers")   # sonst nimmt die Handy-Steuerung die Finger weg
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # sonst Größe 0 und kein Finger kommt an
	for i in 4:
		var c := FormCard.make("ring", 1, Vector2.ZERO)
		c.bare = true
		add_child(c)
		_cards.append(c)
	get_viewport().size_changed.connect(refresh)


## Im Lauf stehen die freigeschalteten Formen vorn.
func _forms() -> Array:
	var all := SkillData.FORMS.keys()
	if bar == null:
		return all
	var open := owned()
	return all.filter(func(f): return open.has(f)) + all.filter(func(f): return not open.has(f))


## Freigeschaltete Formen mit höchster Stufe aus dem Erbe.
static func owned() -> Dictionary:
	var out := {}
	var d: Dictionary = SaveGameScript.erbe().get("forms", {})
	for f in d:
		out[f] = int(d[f])
	return out


## Was ein Antippen der Karte tut: [Text, Preis in Asche (0 = nichts zu kaufen), neue Stufe].
func _offer(f: String) -> Array:
	var cap: int = owned().get(f, 0)
	var lv: int = _have().get(f, 0)
	if lv >= 3:
		return ["✓ level III", 0, 3]
	if bar and lv >= cap:   # im Lauf nur, was im Legacy freigeschaltet ist
		return ["Locked – unlock in Legacy" if lv == 0 else "✓ level %s – unlock %s in Legacy" % [
				SkillData.ROMAN[lv], SkillData.ROMAN[lv + 1]], 0, lv]
	var learn: Array = Config.run_form_price if bar else Config.legacy_form_price
	var raise: Array = Config.run_raise_price if bar else Config.legacy_raise_price
	if lv == 0:
		return ["Buy" if bar else "Unlock", learn[SkillData.FORMS[f][1] - 1], 1]
	return [("Raise to " if bar else "Unlock ") + SkillData.ROMAN[lv + 1], raise[lv - 1], lv + 1]


## Was man auf dieser Seite schon hat {Form: Stufe}.
func _have() -> Dictionary:
	return bar.run_forms if bar else owned()


func _ash() -> int:
	if bar:
		return int(get_tree().get_first_node_in_group("fortress").amount("asche"))
	return int(SaveGameScript.erbe().get("asche", 0))


func refresh() -> void:
	if not visible:
		return
	var vp := get_viewport_rect().size
	var col := UiStyle.column(vp)
	_s = minf(col.size.x / SIZE.x, vp.y / SIZE.y)
	_o = Vector2(col.get_center().x - SIZE.x * _s / 2.0, (vp.y - SIZE.y * _s) / 2.0)
	var forms := _forms()
	var have := _have()
	page = clampi(page, 0, (forms.size() - 1) / 4)
	for i in 4:
		var k := page * 4 + i
		var c := _cards[i]
		c.visible = k < forms.size()
		if not c.visible:
			continue
		var f: String = forms[k]
		c.form = f
		c.level = maxi(1, have.get(f, 0))
		c.note = "+%.1f s wind-up" % SkillData.form_windup(f, c.level)
		c.users = SkillData.users_of(f)
		c.owned = c.users
		c.modulate.a = 1.0 if have.has(f) or (_offer(f)[1] > 0 and _offer(f)[1] <= _ash()) else 0.5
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
	var font := get_theme_default_font()
	var fs := func(px: float) -> int: return maxi(8, int(px * _s))
	var ash := _ash()
	draw_string(font, _at(Vector2(40, 628)), "SHAPES", HORIZONTAL_ALIGNMENT_LEFT, -1, fs.call(56), GOLD)
	draw_string(font, _at(Vector2(900, 622)), ("%d ash in storage" if bar else "%d ash") % ash, HORIZONTAL_ALIGNMENT_RIGHT, 390 * _s, fs.call(30), GOLD)
	draw_multiline_string(font, _at(Vector2(40, 700)), ("Buy shapes with ash from your storage. They last for this run and work " +
			"for every attack shown on the card. Ash you keep goes to your legacy. " if bar else
			"Every run starts with basic shapes at level I. What you unlock here can be bought with ash during every run. " +
			"Tap a card to unlock it, tap again for its next level. ") +
			"Hexes: yellow 25 %, orange 50 %, red 75 %, purple 100 % damage.", HORIZONTAL_ALIGNMENT_LEFT, 1260 * _s,
			fs.call(24), 3, DIM)
	if _msg != "":
		draw_string(font, _at(Vector2(40, 2708)), _msg, HORIZONTAL_ALIGNMENT_CENTER, 1260 * _s, fs.call(28),
				Color(0.62, 0.9, 0.62) if _msg_ok else Color(1, 0.45, 0.35))
	# Preis unter jeder Karte
	var forms := _forms()
	for i in 4:
		var k := page * 4 + i
		if k >= forms.size():
			continue
		var o := _offer(forms[k])
		var line: String = o[0] + (" · %d ash" % o[1] if o[1] > 0 else "")
		var col := (GOLD if ash >= o[1] else Color(1, 0.45, 0.35)) if o[1] > 0 else Color(0.62, 0.9, 0.62) if o[2] > 0 else DIM
		var r: Rect2 = CARDS[i]
		draw_string(font, _at(Vector2(r.position.x - 20, r.end.y + 50)), line, HORIZONTAL_ALIGNMENT_CENTER,
				(r.size.x + 40) * _s, fs.call(26), col)
	# Blättern, Zurück
	var pages := (forms.size() + 3) / 4
	draw_string(font, _at(Vector2(PREV.end.x, 2640)), "%d / %d" % [page + 1, pages], HORIZONTAL_ALIGNMENT_CENTER,
			(NEXT.position.x - PREV.end.x) * _s, fs.call(40), GOLD)
	draw_string(font, _at(PREV.position + Vector2(0, 75)), "‹ PREV", HORIZONTAL_ALIGNMENT_CENTER, PREV.size.x * _s,
			fs.call(36), GOLD if page > 0 else DIM * Color(1, 1, 1, 0.4))
	draw_string(font, _at(NEXT.position + Vector2(0, 75)), "NEXT ›", HORIZONTAL_ALIGNMENT_CENTER, NEXT.size.x * _s,
			fs.call(36), GOLD if page < pages - 1 else DIM * Color(1, 1, 1, 0.4))
	draw_string(font, _at(BACK.position + Vector2(20, 70)), "‹ SKILL BAR" if bar else "‹ LEGACY", HORIZONTAL_ALIGNMENT_LEFT, -1, fs.call(34), GOLD)


## Karte angetippt: kaufen, sonst sagen, was fehlt.
func _tap(f: String) -> void:
	var o := _offer(f)
	_msg_ok = false
	if o[1] == 0:
		_msg = SkillData.form_name(f) + ": " + o[0]
		return
	if _ash() < o[1]:
		_msg = "Missing %d ash – %s" % [o[1] - _ash(), "ashcatchers and strong foes yield it" if bar else "survive more nights"]
		return
	if bar:
		get_tree().get_first_node_in_group("fortress").add_good("asche", -o[1])
		bar.run_forms[f] = o[2]
	else:
		var e := SaveGameScript.erbe()
		e["asche"] = int(e["asche"]) - o[1]
		var forms: Dictionary = e.get("forms", {})
		forms[f] = o[2]
		e["forms"] = forms
		SaveGameScript.erbe_write(e)
	Sfx.play("pickup")
	_msg_ok = true
	_msg = "%s %s %s" % [SkillData.form_name(f), SkillData.ROMAN[o[2]], "is yours for this run" if bar else "can now be bought in every run"]


func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	accept_event()
	var p: Vector2 = e.position
	if _rect(BACK).has_point(p):
		visible = false
		closed.emit()
		return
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
	refresh()
