## Im Menü am Dorffeuer (31.12.): was aus dem Helden werden kann. Je Endgame-Build ein Feld mit seinen neun Zeichen; antippen
## zeigt, wie man es spielt und woher jedes Teil kommt, setzt das Ziel oder ruft die Vision. Regeln: builds/builds.gd.
class_name BuildsPage
extends VBoxContainer

const DIM := Color(1, 1, 1, 0.5)
const DONE := Color(1.0, 0.62, 0.3)

var player: Node3D
var close: Callable                # schließt das Menü (vor der Vision)
var _open := ""


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_open = player.builds.goal
	refresh()


func refresh() -> void:
	for c in get_children():
		c.queue_free()
	var b: Builds = player.builds
	add_child(UiStyle.section("What the fire could make of you"))
	add_child(_text("Nine parts to each. Every part works on its own, and you may mix them as you like.", 20, DIM))
	if b.grace > 0:
		_limits(b)
	var list := BuildData.DEFS.keys()
	list.sort_custom(func(x, y): return b.count(x) > b.count(y))
	for id in list:
		_build(b, id)
	UiStyle.pass_touch(self)


func _build(b: Builds, id: String) -> void:
	var d: Dictionary = BuildData.DEFS[id]
	var btn := UiStyle.button("", Color(1, 0.75, 0.4) if b.goal == id else Color(0.55, 0.52, 0.5), 20, Vector2(0, 116), b.goal == id)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := _text(d["name"], 28, Color(1, 0.86, 0.68))
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var n := _text("%s%d of 9" % ["Your goal · " if b.goal == id else "", b.count(id)], 20, DONE if b.goal == id else DIM)
	n.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(n)
	col.add_child(head)
	col.add_child(_text(d["line"], 20, Color(1, 1, 1, 0.7)))
	col.add_child(_marks(b, id))
	btn.add_child(col)
	btn.pressed.connect(func() -> void:
		_open = "" if _open == id else id
		refresh())
	add_child(btn)
	if _open != id:
		return
	add_child(_text(d["how"], 22, Color(1, 0.9, 0.78)))
	for part in BuildData.PARTS:
		var on: bool = b.done(id, part)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		var l := _text(BuildData.PARTS[part], 21, DONE if on else DIM)
		l.custom_minimum_size.x = 118
		row.add_child(l)
		var t := _text(_what(id, part) if on else BuildData.how(id, part), 20, Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.62))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		add_child(row)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var goal := _button("Let go of this goal" if b.goal == id else "Make it your goal\nRunes, cards and bosses lean toward it", true, func() -> void:
		b.set_goal("" if b.goal == id else id)
		Sfx.play("chime", 0.0, 0.0)
		refresh())
	row.add_child(goal)
	var why := Vision.blocker(player)
	row.add_child(_button("Look into the fire\n" + (why if why != "" else "20 seconds as what you could be"), why == "", func() -> void:
		close.call()
		Vision.begin(player, id)))
	add_child(row)


## Neun Kerben: glühend, was er hat.
func _marks(b: Builds, id: String) -> Control:
	var got := BuildData.PARTS.keys().map(func(p): return b.done(id, p))
	var c := Control.new()
	c.custom_minimum_size.y = 18
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		for i in 9:
			var x := i * (c.size.x + 8.0) / 9.0
			var w := (c.size.x + 8.0) / 9.0 - 8.0
			c.draw_rect(Rect2(x, 8, w, 3), Color(1, 1, 1, 0.12))
			if got[i]:
				c.draw_rect(Rect2(x, 5, w, 9), Color(DONE, 0.16))
				c.draw_rect(Rect2(x, 8, w, 3), DONE))
	return c


func _what(id: String, part: String) -> String:
	var d: Dictionary = BuildData.DEFS[id]
	match part:
		"core": return SkillData.DEFS[d["core"][0]]["name"]
		"combo": return "In your bar"
		"way": return BuildingData.PATHS[d["way"].get_slice("_", 0)][d["way"].get_slice("_", 1)][0]
		"staff", "hearth": return ", ".join(d[part].map(RuneData.name_of))
		"charm": return "%s: %s" % [BuildData.part_name(id, part), TalismanData.desc_of(d["charm"])]
		"blade": return "%s: %s" % d["blade"]
		"armor": return d["armor"][2]
	return "%s. %s" % [d["lift"]["charm"], d["lift"]["blade"]]


## Nach dem Avatar: zwei Grenzen dürfen fallen.
func _limits(b: Builds) -> void:
	add_child(_text("The Avatar is broken. %s may fall: choose." % ["One limit" if b.grace == 1 else "%d limits" % b.grace], 24, DONE))
	var poor: bool = b.fort().amount("asche") < Config.limit_ash
	for k in b.liftable():
		add_child(_button("%s · %d ash%s\n%s" % [Builds.title(k), Config.limit_ash, " (in storage: %d)" % int(b.fort().amount("asche")) if poor else "",
				Builds.lift_text(k)], not poor, func() -> void:
			b.lift(k)
			refresh()))


func _button(text: String, on: bool, what: Callable) -> Button:
	var b := UiStyle.button(text, Color(0.95, 0.8, 0.55), 20, Vector2(0, 92))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not on
	b.pressed.connect(what)
	return b


func _text(text: String, fs: int, col: Color) -> Label:
	var l := UiStyle.label(text, fs, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l
