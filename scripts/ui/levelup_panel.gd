## Stufenaufstieg: Spiel pausiert, 3 große Skillkarten zur Auswahl (16.12.), eine antippen.
## Angebote: neue Skills (jeden Skill gibt es nur einmal) oder eine Stufe mehr für einen
## Skill, den man schon hat. Neue Skills landen im Vorrat (einsetzen über „Leiste umbauen“).
extends Control

@export var player: Node3D
@export var touch_controls: Control

## Kleine Boni, falls kaum noch Skills übrig sind.
const BONI := {
	"b_health": {"name": "Toughness", "desc": "+15 max health"},
	"b_wick": {"name": "Long Wick", "desc": "+20 s lantern burn time"},
}

var _queue: Array[int] = []      # noch offene Stufenaufstiege
var _box: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_to_group("touch_blockers")
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.offset_left = 36
	_box.offset_right = -36
	UiStyle.keep_in_column(_box, 36)
	_box.offset_top = 210
	_box.offset_bottom = -60
	_box.add_theme_constant_override("separation", 22)
	add_child(_box)
	add_to_group("levelup")


## Vom HUD, nachdem der Aufstieg gefeiert wurde (Glut angekommen, Knall).
func open_level(level: int) -> void:
	_queue.append(level)
	if not visible:
		_open_next()


func _open_next() -> void:
	if _queue.is_empty():
		visible = false
		get_tree().paused = false
		return
	var level: int = _queue.pop_front()
	if level in Config.extra_slot_levels:
		player.skill_bar.add_slot()
		get_tree().call_group("hud", "toast", "New empty slot in the skill bar – fill it in the “Bar” menu")
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	for c in _box.get_children():
		c.queue_free()
	_box.add_child(UiStyle.label("Level %d reached!" % level, 46, Color(1, 0.8, 0.45)))
	_box.add_child(UiStyle.label("Choose an ability", 28, Color(1, 1, 1, 0.7)))
	var row := _row()
	for id in _pick_options():
		row.add_child(_card(id))
	_pop_in(row)


## Karten klappen nacheinander auf (16.12., Reel „Level-ups juicy“): klein und blass → mit Überschwung groß.
func _pop_in(row: Control) -> void:
	for i in row.get_child_count():
		var b: Control = row.get_child(i)
		b.modulate.a = 0.0
		b.scale = Vector2(0.55, 0.55)
		b.resized.connect(func(): b.pivot_offset = b.size / 2.0)
		var tw := create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector2.ONE, 0.4).set_delay(0.13 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "modulate:a", 1.0, 0.2).set_delay(0.13 * i)


## 3 verschiedene Angebote: "new:<id>" (neuer Skill) oder "up:<id>" (Verbesserung); sonst Boni.
## Eins davon verbessert immer einen Skill aus der Leiste (26.12., Max: „man fühlt sich so schwach“).
func _pick_options() -> Array[String]:
	var pool: Array[String] = []
	var bar: Node = player.skill_bar
	var dark_ok: bool = player.madness.value >= Config.madness_dark_offer
	for id in SkillData.DEFS:
		if SkillData.is_dark(id) and not dark_ok and not bar.owns(id):
			continue   # dunkle Skills nur bei Wahnsinn
		if not bar.owns(id):
			pool.append("new:" + id)
		elif bar.level_of(id) < Config.max_skill_level:
			pool.append("up:" + id)
	pool.shuffle()
	var out: Array[String] = pool.filter(func(id): return id.begins_with("up:") and bar.slots.has(id.substr(3))).slice(0, 1)
	for id in pool:
		if out.size() < 3 and not out.has(id):
			out.append(id)
	out.shuffle()
	var boni := BONI.keys()
	boni.shuffle()
	for b in boni:
		if out.size() < 3:
			out.append(b)
	return out


func _card(id: String) -> Button:
	var text: String
	var col: Color
	if BONI.has(id):
		text = "%s\nBonus\n%s" % [BONI[id]["name"], BONI[id]["desc"]]
		col = Color(0.6, 0.9, 0.6)
	elif id.begins_with("new:"):
		var sid := id.substr(4)
		text = ("DARK: " if SkillData.is_dark(sid) else ("LIGHT: " if SkillData.is_light(sid) else "NEW: ")) + UiStyle.skill_text(sid) + SkillData.combo_text(sid, player.skill_bar.owns)
		col = SkillData.color(sid)
	else:
		var sid := id.substr(3)
		var next: int = player.skill_bar.level_of(sid) + 1
		if player.skill_bar.needs_branch(sid):
			var br: Dictionary = SkillData.BRANCHES[sid]
			text = "%s – level %d\nChoose a branch: %s or %s" % [SkillData.DEFS[sid]["name"], next,
					br["a"][0], br["b"][0]]
		else:
			text = "%s – level %d\n%s" % [SkillData.DEFS[sid]["name"], next, SkillData.upgrade_text(sid)]
		col = SkillData.color(sid).lerp(Color(1, 1, 0.6), 0.3)
	var sid := id.substr(id.find(":") + 1)
	var bar: Node = player.skill_bar
	var card: SkillCard
	if BONI.has(id):
		card = SkillCard.make("", 1, "", Vector2.ZERO)
		card.title = BONI[id]["name"]
	else:
		card = SkillCard.make(sid, bar.level_of(sid) + 1 if bar.owns(sid) else 1, bar.branches.get(sid, ""), Vector2.ZERO,
				text.get_slice(":", 0) if id.begins_with("new:") else "")
	var b := _card_button(card, text.substr(text.find("\n") + 1), col)
	b.pressed.connect(_choose.bind(id))
	return b


## Reihe für die Karten zur Auswahl, mittig.
func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(row)
	return row


## Große Skillkarte zum Antippen (Max, 16.12.), darunter klein, was sie kann.
func _card_button(card: SkillCard, text: String, col: Color) -> Button:
	var b := UiStyle.button("", col, 18, Vector2(0, 680))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(0, 390)
	v.add_child(card)
	var l := UiStyle.label(text, 19, Color(1, 1, 1, 0.75))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.add_child(v)
	return b


func _choose(id: String) -> void:
	match id:
		"b_health":
			player.bonus_hp += 15.0
			player.heal(15.0)
		"b_wick":
			player.bonus_wick += 20.0
			player.lantern.fuel += 20.0
		_:
			if id.begins_with("up:"):
				var sid := id.substr(3)
				if player.skill_bar.needs_branch(sid):
					_show_branches(sid)
					return
				player.skill_bar.upgrade(sid)
			else:
				var sid := id.substr(4)
				var in_bar: bool = player.skill_bar.add_skill(sid)
				if not in_bar:
					get_tree().call_group("hud", "toast", "%s is in the stash – slot it in the “Bar” menu"
							% SkillData.DEFS[sid]["name"])
	_open_next()


## Abzweigung wählen: zwei Karten mit den beiden Regeln des Skills.
func _show_branches(sid: String) -> void:
	for c in _box.get_children():
		c.queue_free()
	_box.add_child(UiStyle.label("%s – level %d" % [SkillData.DEFS[sid]["name"], player.skill_bar.level_of(sid) + 1],
			40, Color(1, 0.8, 0.45)))
	_box.add_child(UiStyle.label("Choose a branch – it's permanent", 26, Color(1, 1, 1, 0.7)))
	var row := _row()
	for b in ["a", "b"]:
		var br: Array = SkillData.BRANCHES[sid][b]
		var card := SkillCard.make(sid, player.skill_bar.level_of(sid) + 1, b, Vector2.ZERO)
		var btn := _card_button(card, br[1], SkillData.color(sid).lerp(Color(1, 1, 0.6), 0.2))
		btn.pressed.connect(_choose_branch.bind(sid, b))
		row.add_child(btn)
	_pop_in(row)


func _choose_branch(sid: String, b: String) -> void:
	player.skill_bar.choose_branch(sid, b)
	player.skill_bar.upgrade(sid)
	get_tree().call_group("hud", "toast", "%s: %s" % [SkillData.DEFS[sid]["name"], SkillData.branch_name(sid, b)])
	_open_next()
