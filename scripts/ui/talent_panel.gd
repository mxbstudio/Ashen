## Talente (Wunsch Max, 2.12.): Talentbaum des Helden und Ausrüstung (6 Plätze) aus den Werkstätten. Knopf „Talente“ oben (Taste K).
## Jede Heldenstufe gibt 1 Talentpunkt. Pausiert das Spiel, solange es offen ist.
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
	_box.add_theme_constant_override("separation", 8)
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
	_open_button = UiStyle.button("Talente" + UiStyle.key_hint("K"), Color(0.75, 0.7, 1.0), 22, Vector2(120, 58))
	_open_button.add_to_group("touch_blockers")
	_open_button.pressed.connect(open)
	_open_button.visible = false
	add_sibling.call_deferred(_open_button)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var show: bool = player.is_alive() and not visible and not get_tree().paused
	if _open_button.visible != show:
		_open_button.visible = show
	var t := "Talente (%d)" % player.talent_points if player.talent_points > 0 else "Talente"
	t += UiStyle.key_hint("K")
	if _open_button.text != t:
		_open_button.text = t
	_open_button.position = Vector2(UiStyle.column(get_viewport_rect().size).position.x + 10, 336)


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
	_box.add_child(UiStyle.label("Talente", 40, Color(0.8, 0.75, 1.0)))
	_box.add_child(UiStyle.label("Heldenstufe %d · Leben %d · Talentpunkte: %d" % [player.level, int(player.max_hp()),
			player.talent_points], 26, Color(0.7, 1, 0.7) if player.talent_points > 0 else Color(1, 0.9, 0.7)))
	_box.add_child(UiStyle.label("Jede Heldenstufe gibt 1 Talentpunkt. Die zweite Reihe eines Astes ist ab %d Punkten im Ast frei, "
			% TalentData.TIER_POINTS[1] + "die dritte ab %d." % TalentData.TIER_POINTS[2], 20, Color(1, 1, 1, 0.55)))
	for br in TalentData.BRANCHES:
		var h := UiStyle.label("%s (%d Punkte)" % [br, player.branch_points(br)], 30, Color(1, 0.75, 0.4))
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_box.add_child(h)
		for id in TalentData.in_branch(br):
			_box.add_child(_talent_button(id))
	_gear_rows()
	UiStyle.pass_touch(_box)


func _talent_button(id: String) -> Control:
	var d: Dictionary = TalentData.DEFS[id]
	var rank: int = player.talent(id)
	var need: int = TalentData.TIER_POINTS[d["tier"]]
	var locked: bool = player.branch_points(d["branch"]) < need
	var text := "%s  %d/%d\n%s" % [d["name"], rank, d["max"], TalentData.desc(id)]
	if locked:
		text += "\n(frei ab %d Punkten in %s)" % [need, d["branch"]]
	var full: bool = rank >= d["max"]
	var col := Color(0.6, 0.9, 0.6) if full else (Color(0.5, 0.5, 0.55) if locked else Color(0.8, 0.75, 1.0))
	var b := UiStyle.button(text, col, 21, Vector2(0, 96))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.disabled = not player.can_learn(id)
	b.pressed.connect(func():
		if player.learn(id):
			Sfx.play("pickup", 0.0, 0.0)
		_rebuild())
	return b


## Ausrüstung (Wunsch Max, achter Chat): sechs Plätze, je ein Teil bei der passenden Werkstatt bestellen.
## Die Werkstatt fertigt es vor ihrer üblichen Ware, dann wird es ins Lager getragen und der Held legt es an.
func _gear_rows() -> void:
	var h := UiStyle.label("Ausrüstung (%d/%d)" % [player.gear.size(), GearData.SLOTS.size()], 30, Color(1, 0.75, 0.4))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h)
	for slot in GearData.SLOTS:
		var d: Dictionary = GearData.DEFS[slot]
		var why: String = fortress.gear_blocker(slot)
		var head := "%s: %s – %s" % [GearData.SLOT_NAMES[slot], d["name"], GearData.effect_text(slot)]
		var text: String
		var col := Color(0.7, 0.75, 0.85)
		if why == "angelegt":
			text = "✓ " + head
			col = Color(0.6, 0.9, 0.6)
		elif why == "bestellt":
			text = "%s\nbestellt bei der %s – tippen zum Abbestellen" % [head, GearData.SHOP_NAMES[d["shop"]]]
			col = Color(1, 0.85, 0.5)
		elif why != "":
			text = "%s\n%s · %s" % [head, GearData.cost_text(slot), why]
			col = Color(0.5, 0.5, 0.55)
		else:
			text = "%s\nbestellen bei der %s: %s" % [head, GearData.SHOP_NAMES[d["shop"]], GearData.cost_text(slot)]
		var b := UiStyle.button(text, col, 21, Vector2(0, 84))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = why != "" and why != "bestellt"
		var made := false
		for o in fortress.gear_orders:
			if o["slot"] == slot and o["made"]:
				made = true
		if made:
			b.text = "%s\nfertig – wird ins Lager gebracht" % head
			b.disabled = true
		b.pressed.connect(func():
			if fortress.gear_ordered(slot):
				fortress.cancel_gear(slot)
			else:
				fortress.order_gear(slot)
			_rebuild())
		_box.add_child(b)
	_box.add_child(UiStyle.label("Bestellte Teile fertigt die Werkstatt vor ihrer üblichen Ware. Liegt ein Teil im Lager, "
			+ "legt der Held es an.", 20, Color(1, 1, 1, 0.55)))

