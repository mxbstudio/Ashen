## Ausrüstung (Wunsch Max, 2.12.): oben die Glutrunen im Stab (rune_panel.gd), darunter drei Teile aus der Schmiede.
## Knopf „Gear“ oben (Taste K). Pausiert das Spiel, solange es offen ist.
extends Control

@export var player: Node3D
@export var fortress: Node3D
@export var touch_controls: Control

var _open_button: Button
var _box: VBoxContainer
var _runes: RunePanel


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
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("separation", 26)
	scroll.add_child(all)
	_runes = RunePanel.new()
	_runes.runes = player.runes
	all.add_child(_runes)
	all.add_child(_box)
	UiStyle.done_button(self, "Done", close)
	_open_button = UiStyle.icon_button("gear", "Gear" + UiStyle.key_hint("K"))
	_open_button.pressed.connect(open)
	_open_button.visible = false
	add_sibling.call_deferred(_open_button)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var show: bool = player.is_alive() and not visible and not get_tree().paused
	if _open_button.visible != show:
		_open_button.visible = show
	var t := "Gear" + UiStyle.key_hint("K")
	if _open_button.text != t:
		_open_button.text = t
	UiStyle.place_in_row(_open_button, 4)


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	_runes.refresh()
	_rebuild()


func close() -> void:
	visible = false
	get_tree().paused = false


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	_gear_rows()
	UiStyle.pass_touch(_box)


## Ausrüstung (Wunsch Max, achter Chat): sechs Plätze, je ein Teil bei der passenden Werkstatt bestellen.
## Die Werkstatt fertigt es vor ihrer üblichen Ware, dann wird es ins Lager getragen und der Held legt es an.
func _gear_rows() -> void:
	var h := UiStyle.label("Gear (%d/%d)" % [player.gear.size(), GearData.SLOTS.size()], 30, Color(1, 0.75, 0.4))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h)
	for slot in GearData.SLOTS:
		var d: Dictionary = GearData.DEFS[slot]
		var why: String = fortress.crafting.gear_blocker(slot)
		var head := "%s: %s – %s" % [GearData.SLOT_NAMES[slot], d["name"], GearData.effect_text(slot)]
		var text: String
		var col := Color(0.7, 0.75, 0.85)
		if why == "equipped":
			text = "✓ " + head
			col = Color(0.6, 0.9, 0.6)
		elif why == "ordered":
			var no := []
			for b in fortress.buildings:
				if b.has_forge():
					no = fortress.crafting.lacks(d["in"], b).map(Goods.name_of)
			text = "%s\nordered from the %s%s – tap to cancel" % [head, GearData.SHOP_NAMES[d["shop"]],
					"" if no.is_empty() else ", waits for " + " and ".join(no)]
			col = Color(1, 0.85, 0.5)
		elif why != "":
			text = "%s\n%s · %s" % [head, GearData.cost_text(slot), why]
			col = Color(0.5, 0.5, 0.55)
		else:
			text = "%s\norder from the %s: %s" % [head, GearData.SHOP_NAMES[d["shop"]], GearData.cost_text(slot)]
		var b := UiStyle.button(text, col, 21, Vector2(0, 84))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = why != "" and why != "ordered"
		var made := false
		for o in fortress.crafting.gear_orders:
			if o["slot"] == slot and o["made"]:
				made = true
		if made:
			b.text = "%s\ndone – being taken to storage" % head
			b.disabled = true
		b.pressed.connect(func():
			if fortress.crafting.gear_ordered(slot):
				fortress.crafting.cancel_gear(slot)
			else:
				fortress.crafting.order_gear(slot)
			_rebuild())
		_box.add_child(b)
	_box.add_child(UiStyle.label("The workshop makes ordered pieces before its usual goods. Once a piece is in storage, "
			+ "the hero puts it on.", 20, Color(1, 1, 1, 0.55)))

