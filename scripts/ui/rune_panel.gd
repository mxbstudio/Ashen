## Glutrunen im Ausrüstungs-Menü (24.12.): drei Fassungen, darunter der Satz, den sie sprechen, der Beutel und der Kodex.
## Am Dorffeuer (hearth_panel.gd) dieselbe Ansicht für hearth_runes.gd: dort kostet das Erwachen Asche.
## Fassung antippen = wählen, Rune im Beutel antippen = einsetzen (gewählte Fassung, sonst die erste leere).
class_name RunePanel
extends VBoxContainer

const GOLD := Color(1, 0.75, 0.4)
const DIM := Color(1, 1, 1, 0.5)

var runes: RuneSockets
var _pick := 0
var _seen := ""                   # Rune, deren drei Texte unten stehen


func _ready() -> void:
	add_theme_constant_override("separation", 10)


func refresh() -> void:
	for c in get_children():
		c.queue_free()
	var locked: bool = get_tree().get_first_node_in_group("siege").active
	var hearth := runes as HearthRunes
	add_child(_line("Runes in the hearth" if hearth else "Runes in your staff", 30, GOLD))
	if hearth and not hearth.open:
		add_child(_text("The stones around the fire are silent. They open once all three sockets of your staff are filled.", 22, DIM))
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	for i in 3:
		row.add_child(_socket(i, locked))
	add_child(row)
	var says := _text(_says(), 28, Color(1, 0.86, 0.68))
	says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(says)
	if locked:
		add_child(_text("The runes hold fast while the gate is under siege.", 20, DIM))
	elif RuneData.almost(runes.slots, runes.place) != "":
		add_child(_text("The stones tremble. Something stirs …", 21, Color(1, 0.5, 0.2)))
	if hearth:
		_ash(hearth)
	_pouch(locked)
	_codex()
	UiStyle.pass_touch(self)


func _says() -> String:
	var s := runes.slots
	if s == ["", "", ""]:
		return "Three runes speak a sentence: when, then, and."
	var w := RuneData.word_of(s, runes.place)
	var t := RuneData.sentence(s, runes.place)
	if w != "" and Runes.known_words().has(w):
		t = "%s. %s Here %s." % [RuneData.WORDS[w]["name"], t, RuneData.WORDS[w]["text"]]
	for i in 3:
		if s[i] != "" and not runes.awake(i):
			return t + ("\nCold runes awaken through burning ash." if runes is HearthRunes else "\nCold runes awaken through the embers of the slain.")
	return t


## Dorffeuer: Runen mit Asche wecken, Ember mit Asche auslösen, und was noch aufs Tor wartet.
func _ash(h: HearthRunes) -> void:
	var have := int(h.fort.amount("asche"))
	if h.lacking() > 0:
		_action("Awaken the runes\n%d ash (in storage: %d)" % [h.lacking(), have], have > 0, h.awaken)
	elif h.slots[0] == "glut":
		var why := h.ash_blocker()
		_action("Feed the hearth\n" + (why if why != "" else "%d ash (in storage: %d)" % [Config.hearth_ash, have]), why == "", h.burn_ash)
	if h.slots[1] in HearthRunes.WAR:
		add_child(_text("Help for the gate waits until the gate is attacked, up to three at a time and %d a night. Waiting: %d" % [
				Config.hearth_war, h.waiting.size()], 20, DIM))


func _action(text: String, on: bool, what: Callable) -> void:
	var b := UiStyle.button(text, GOLD, 22, Vector2(0, 84))
	b.disabled = not on
	b.pressed.connect(func() -> void:
		what.call()
		refresh())
	add_child(b)


func _socket(i: int, locked: bool) -> Control:
	var id: String = runes.slots[i]
	var b := UiStyle.button("", GOLD if i == _pick else Color(0.55, 0.52, 0.5), 20, Vector2(0, 262))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = locked
	var twin := id != "" and runes.slots.count(id) > 1
	var pic := RuneFx.picture(id, 158, runes.embers[i] / Config.rune_wake, 2.0 if twin and runes.awake(i) else 1.2, 1.0 if id != "" else 0.55)
	_place(b, pic, 46)
	_place(b, _line(RuneData.PARTS[i], 20, GOLD if i == _pick else DIM), 10)
	_place(b, _line(RuneData.name_of(id) if id != "" else "empty", 22, Color.WHITE if id != "" else DIM), 220)
	b.pressed.connect(func() -> void:
		if _pick == i and id != "":   # zweites Antippen nimmt sie heraus
			runes.put(i, "")
			Sfx.play("pickup", -4.0, 0.0)
		_pick = i
		_seen = id
		refresh())
	return b


## Kind mittig im Knopf, y Pixel unter dem oberen Rand
func _place(b: Control, c: Control, y: float) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_CENTER_TOP if c is ColorRect else Control.PRESET_TOP_WIDE)
	b.add_child(c)
	c.offset_top = y
	if c is ColorRect:
		c.offset_left = -c.custom_minimum_size.x / 2.0
		c.offset_right = c.custom_minimum_size.x / 2.0
		c.offset_bottom = y + c.custom_minimum_size.y
	else:
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _pouch(locked: bool) -> void:
	add_child(_line("Pouch", 26, GOLD))
	if runes.bag.is_empty():
		add_child(_text("Empty. Slain enemies and every boss leave runes behind.", 20, DIM))
	var grid := HFlowContainer.new()
	for id in RuneData.ORDER:
		if not runes.bag.has(id):
			continue
		var b := UiStyle.button("", GOLD if id == _seen else Color(0.55, 0.52, 0.5), 18, Vector2(112, 138))
		_place(b, RuneFx.picture(id, 88, 1.0, 0.8), 10)
		_place(b, _line("%s ×%d" % [RuneData.name_of(id), runes.bag[id]] if runes.bag[id] > 1 else RuneData.name_of(id), 18), 106)
		b.pressed.connect(func() -> void:
			_seen = id
			if not locked:
				_insert(id)
			refresh())
		grid.add_child(b)
	add_child(grid)
	if _seen != "":
		var say: Array = RuneData.DEFS[_seen][runes.place]
		var lines := GridContainer.new()
		lines.columns = 2
		lines.add_theme_constant_override("h_separation", 18)
		lines.add_child(_line(RuneData.name_of(_seen), 24, Color(1, 0.86, 0.68)))
		lines.add_child(Control.new())
		for i in 3:
			lines.add_child(_line(RuneData.PARTS[i], 19, GOLD if i == _pick else DIM))
			lines.add_child(_line(say[i], 22))
		add_child(lines)


## In die gewählte Fassung, danach rückt die Wahl zur nächsten leeren.
func _insert(id: String) -> void:
	if runes.slots[_pick] != "" and runes.slots.has(""):
		_pick = runes.slots.find("")
	runes.put(_pick, id)
	Sfx.play("chime", 0.0, 0.0, Runes.pitch(id))
	if runes.slots.has(""):
		_pick = runes.slots.find("")


func _codex() -> void:
	var pool: Array = runes.get_tree().get_first_node_in_group("player").runes.pool
	add_child(_text("Ten runes lie in this world:" if pool.size() == 10 else "Runes in this world:", 20, DIM))
	var all := HFlowContainer.new()
	for id in pool:
		all.add_child(RuneFx.picture(id, 58, 1.0, 0.8))
	add_child(all)
	var words := RuneData.words(runes.place) + ["covenant"]
	var known := Runes.known_words().filter(func(w): return words.has(w))
	add_child(_line("Runewords  %d/%d" % [known.size(), words.size()], 26, GOLD))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	add_child(grid)
	for w in words:
		var d: Dictionary = RuneData.WORDS[w]
		var on := known.has(w)
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 0)
		var here: bool = d["runes"].all(func(id): return id == "" or pool.has(id))
		for id in d["runes"]:
			row.add_child(RuneFx.picture(id if on else "", 52, 1.0, 1.0, 1.0 if on and here else 0.55))
		var t := _text("%s\n%s" % [d["name"], d["text"] if here else "not in this world"] if on else "? ? ?", 18, Color(1, 0.86, 0.68) if on and here else DIM)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(t)
		grid.add_child(row)


func _line(text: String, fs: int, col := Color(1, 1, 1, 0.9)) -> Label:
	var l := UiStyle.label(text, fs, col)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _text(text: String, fs: int, col := Color(1, 1, 1, 0.9)) -> Label:
	var l := UiStyle.label(text, fs, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l
