## Aschekarte im Menü am Dorffeuer (31.12.): was von der Welt noch da ist, welcher Ort als Nächstes fällt, wo Laternen brennen.
## Einen Ort antippen zeigt seine Gabe; hier ruft der Held Flammen zurück und holt Orte heim, die das Dunkel nach einer Nacht des
## Avatars hergeben muss. Regeln: zones/unmaking.gd.
class_name UnmakingMap
extends VBoxContainer

const AREA := Rect2(-440, -432, 880, 446)
const PIC := 78.0
const RUIN := "ruin"           # die Ruine des besten Laufs (zones/ruin.gd) steht mit auf der Karte

var _pick := ""
var _map := ColorRect.new()
var _text := VBoxContainer.new()
var _pics := {}


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	add_child(UiStyle.section("The world that is left"))
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/unmaking_karte.gdshader")
	m.set_shader_parameter("ash_tex", preload("res://assets/look/asche.png"))
	m.set_shader_parameter("noise_tex", preload("res://assets/look/rausch.png"))
	m.set_shader_parameter("area", Vector4(AREA.position.x, AREA.position.y, AREA.size.x, AREA.size.y))
	_map.material = m
	add_child(_map)
	var top := Control.new()       # Zeichen über der Asche
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.mouse_filter = Control.MOUSE_FILTER_PASS
	top.draw.connect(_draw_places.bind(top))
	top.gui_input.connect(_tap)
	_map.add_child(top)
	_map.resized.connect(func() -> void: _map.custom_minimum_size.y = _map.size.x * AREA.size.y / AREA.size.x)
	for w in Wegmarken.MARKS:
		_pics[w[3]] = load("res://assets/look/wegmarken/%s.png" % w[3])
	if Ruin.standing():
		_pics[RUIN] = MaskArt.texture(Run.rival["mask"])
	_text.add_theme_constant_override("separation", 10)
	add_child(_text)
	_pick = Unmaking.it.next()
	_refresh()


func _refresh() -> void:
	Unmaking.it.show_in(_map.material)
	_map.get_child(0).queue_redraw()
	for c in _text.get_children():
		c.queue_free()
	var u := Unmaking.it
	var day: int = u._fort.day
	if not u.lamps.is_empty():
		var n := LanternRoad.it.nights()
		_line("Light for %s" % ("one night" if n == 1 else "%d nights" % n if n > 0 else "tonight is not certain"), 28, UiStyle.BONE if n > 1 else Color(1, 0.5, 0.35))
		_line("%d tallow in storage. It drips from everything you kill outside." % int(u._fort.amount("talg")), 21, Color(1, 1, 1, 0.55))
	if u.owed > 0:
		_line("The dark owes you %s. Choose what comes home." % ("one place" if u.owed == 1 else Run.number(u.owed) + " places"), 24, UiStyle.EMBER)
	if _pick == "":
		return
	if _pick == RUIN:
		_ruin_text(day)
		UiStyle.pass_touch(_text)
		return
	_line(Unmaking.title(_pick), 32, UiStyle.BONE)
	_line(Unmaking.GIFTS[_pick][0], 24, Color(0.86, 0.83, 0.77))
	if _pick in u.lamps:
		_line("Your lantern burns here. While it does, the place stands. It drinks %d tallow a night." % LanternRoad.cost(_pick), 21, Color(1, 1, 1, 0.55))
		_button("Call the flame home", func() -> void: u.let_go(_pick))
	elif u.freed(_pick):
		_line("The portal beneath it is shut. The dark has no claim on this place.", 21, Color(1, 1, 1, 0.55))
	elif _pick in u.lost:
		_line("Gone. Where it stood, there is no ground.", 21, Color(1, 1, 1, 0.55))
		if u.owed > 0:
			_button("Take it back from the dark", func() -> void: u.call_back(_pick))
	else:
		var when := ""
		if _pick == u.falling:
			when = "It is coming apart right now."
		elif _pick == u.next():
			var d := day
			while not u.falls(d):
				d += 1
			when = "It falls tonight." if d == day else "It falls in the night after tomorrow." if d == day + 2 else "It falls tomorrow night."
		var free: int = u.lamp_count() - u.lamps.size()
		_line((when + " " if when != "" else "") + ("Hang a lantern on the iron hook there, and it stays, with its gift. You have %s to give." % (
				"one" if free == 1 else str(free)) if free > 0 else "You have no lantern left to hold it. Call one home first." if u.lamps.size() > 0 else ""),
				21, Color(1, 1, 1, 0.55))
	UiStyle.pass_touch(_text)


func _ruin_text(day: int) -> void:
	_line(Ruin.title(), 32, UiStyle.BONE)
	if Ruin.it.beaten:
		_line("His fire is out. What he carried still lies in the ash." if not Ruin.it.taken else "His fire is out, and he is at rest.", 24, Color(0.86, 0.83, 0.77))
	else:
		var names := Ruin.kit(Ruin.strength(day)).map(func(id): return SkillData.DEFS[id]["name"])
		_line("He fights with %s. Whoever lays him to rest takes his lantern, one lost place and one of his powers." % " and ".join(
				[", ".join(names.slice(0, -1)), names[-1]] if names.size() > 1 else names), 24, Color(0.86, 0.83, 0.77))
	var left := Ruin.it.last() - day
	_line("The dark takes the ruin tonight." if left == 0 else "The dark takes the ruin in the night of day %d.%s" % [Ruin.it.last(),
			"" if Ruin.it.beaten or day >= 15 else " He grows stronger as your nights go by."], 21, Color(1, 1, 1, 0.55))


func _line(t: String, px: int, col: Color) -> void:
	var l := UiStyle.label(t, px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_child(l)


func _button(t: String, act: Callable) -> void:
	var b := UiStyle.button(t, UiStyle.EMBER, 24, Vector2(0, 84))
	b.pressed.connect(func() -> void:
		act.call()
		_refresh())
	_text.add_child(b)


func _at(p: Vector2) -> Vector2:
	return (p - AREA.position) / AREA.size * _map.size


func _tap(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
		return
	var best := PIC * 1.1
	for m in Wegmarken.MARKS + _ruin():
		var d := _at(Vector2(m[2].x, m[2].z)).distance_to(e.position)
		if d < best:
			best = d
			_pick = m[3]
	_refresh()


func _draw_places(on: Control) -> void:
	var u := Unmaking.it
	var trails := Outland.trails()
	for i in Outland.TRAILS.size():
		if _stands(i):
			on.draw_polyline(PackedVector2Array(Array(trails[i]).map(_at)), Color(0.05, 0.05, 0.055, 0.75), 3.0, true)
	var gate := _at(Outland.CENTER)
	for s in [-1.0, 1.0]:   # das Tor
		on.draw_rect(Rect2(gate + Vector2(s * 11.0 - 5.0, -20.0), Vector2(10, 24)), Color(0.72, 0.69, 0.63))
	on.draw_rect(Rect2(gate + Vector2(-11, -16), Vector2(22, 5)), Color(0.72, 0.69, 0.63))
	if Ruin.standing():
		on.draw_polyline(PackedVector2Array(Array(Ruin.way()).map(_at)), Color(0.05, 0.05, 0.055, 0.75), 3.0, true)
	for m in Wegmarken.MARKS + _ruin():
		var k: String = m[3]
		var p := _at(Vector2(m[2].x, m[2].z))
		p.x = clampf(p.x, PIC * 0.5, on.size.x - PIC * 0.5)
		var tex: Texture2D = _pics[k]
		var box := tex.get_size() * PIC / maxf(tex.get_width(), tex.get_height())
		var held: bool = k in u.lamps
		if held:   # Laternenschein
			for r in 14:
				on.draw_circle(p, PIC * (0.8 - r * 0.05), Color(1.0, 0.8, 0.58, 0.035), true, -1.0, true)
		if k == RUIN and not Ruin.it.beaten:   # sein kaltes Feuer
			for r in 10:
				on.draw_circle(p, PIC * (0.7 - r * 0.05), Color(Ruin.COLD, 0.03), true, -1.0, true)
		var col := Color(0.2, 0.21, 0.24) if k in u.lost else Color(1.6, 1.5, 1.35) if held else Color(1.25, 1.25, 1.25)
		on.draw_texture_rect(tex, Rect2(p - box * Vector2(0.5, 0.62), box), false, col)
		if Dungeons.anchored(k):       # darunter brennt noch ein Portal
			var q := p + Vector2(PIC * 0.42, PIC * 0.3)
			for r in 7:
				on.draw_circle(q, 15.0 - r * 1.8, Color(1.0, 0.42, 0.12, 0.07), true, -1.0, true)
			on.draw_colored_polygon(PackedVector2Array([q + Vector2(1, -13), q + Vector2(5, 1), q + Vector2(-1, 13), q + Vector2(-4, 2)]), Color(1.0, 0.5, 0.18))
		if k == _pick:
			on.draw_arc(p, PIC * 0.62, 0.0, TAU, 48, Color(UiStyle.BONE, 0.8), 2.0, true)


func _ruin() -> Array:
	return [["", "", Ruin.at(), RUIN]] if Ruin.standing() else []


## Führt über diesen Weg noch einer zu einem Ort?
func _stands(i: int) -> bool:
	var k: String = Outland.TRAILS[i][1]
	return not k in Unmaking.it.lost or Outland.TRAILS.any(func(t): return t[0] == k and not t[1] in Unmaking.it.lost)
