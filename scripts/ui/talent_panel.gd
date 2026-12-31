## Ausrüstung (Wunsch Max, 2.12.): oben die Glutrunen im Stab (rune_panel.gd), darunter Schwert und Rüstung.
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
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_box.add_theme_constant_override("separation", 8)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("separation", 26)
	scroll.add_child(all)
	_runes = RunePanel.new()
	_runes.runes = _sockets()
	all.add_child(_runes)
	all.add_child(_box)
	UiStyle.foot(self, close)
	_make_button()


func _sockets() -> RuneSockets:
	return player.runes


func _make_button() -> void:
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
	_rows()
	UiStyle.pass_touch(_box)


## Schwert: hier bestellen, die Schmiede fertigt es vor ihrer üblichen Ware, dann wird es ins Lager getragen und der Held
## legt es an. Rüstung: nur die Übersicht, gemacht wird sie an der Werkbank in der Schmiede.
func _rows() -> void:
	_box.add_child(_left("Gear", 30, Color(1, 0.75, 0.4)))
	for slot in GearData.DEFS:
		var d: Dictionary = GearData.DEFS[slot]
		var why: String = fortress.crafting.gear_blocker(slot)
		var head := "%s – %s" % [d["name"], GearData.effect_text()]
		var text: String
		var col := Color(0.7, 0.75, 0.85)
		var made: bool = fortress.crafting.gear_orders.any(func(o): return o["slot"] == slot and o["made"])
		if why == "equipped":
			text = "✓ " + head
			col = Color(0.6, 0.9, 0.6)
		elif made:
			text = "%s\ndone – being taken to storage" % head
		elif why == "ordered":
			text = "%s\nordered from the Smithy – tap to cancel" % head
			col = Color(1, 0.85, 0.5)
		elif why != "":
			text = "%s\n%s · %s" % [head, GearData.cost_text(slot), why]
			col = Color(0.5, 0.5, 0.55)
		else:
			text = "%s\norder from the Smithy: %s" % [head, GearData.cost_text(slot)]
		var b := UiStyle.button(text, col, 21, Vector2(0, 84))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = made or (why != "" and why != "ordered")
		b.pressed.connect(func():
			if fortress.crafting.gear_ordered(slot):
				fortress.crafting.cancel_gear(slot)
			else:
				fortress.crafting.order_gear(slot)
			_rebuild())
		_box.add_child(b)
	if player.gear.has("waffe") and player.builds.fort().day > Config.boss_night_every:
		_blades(player.builds)
	_box.add_child(_left("Armor", 30, Color(1, 0.75, 0.4)))
	for z in ArmorData.ZONES:
		var p: Dictionary = player.armor.get(z, {})
		_box.add_child(_left("%s: %s" % [ArmorData.ZONES[z]["name"], "nothing yet" if p.is_empty() else "%s, %s, lined with %s" % [
				ArmorData.SHELLS[p["sh"]]["name"], ArmorData.QUALITY[p["q"]].to_lower(), ArmorData.LININGS[p["lin"]]["name"].to_lower()]],
				22, Color(0.5, 0.5, 0.55) if p.is_empty() else Color(0.85, 0.82, 0.75)))
	var a: Dictionary = player.armor_sum
	if not player.armor.is_empty():
		_box.add_child(_left("+%d health, %+d %% speed, %+d %% ember healing" % [roundi(a["hp"]), roundi(a["speed"] * 100),
				roundi(a["heal"] * 100)], 22, Color(0.6, 0.9, 0.6)))
	for t in a["traits"]:
		_box.add_child(_left(ArmorData.SHELLS[t]["trait"], 22, Color(0.6, 0.9, 0.6)))
	_box.add_child(_left("You make armor yourself: walk to the Smithy (Workshop from level 2) and open the armor bench.",
			20, Color(1, 1, 1, 0.55)))


## Das Schwert umschmieden (Endgame-Builds): Jede Klinge ist danach seine, außerhalb der Belagerung wechselt er frei.
func _blades(b: Builds) -> void:
	_box.add_child(_left("Reforge the sword", 24, Color(1, 0.75, 0.4)))
	var why: String = fortress.missing_text(Config.blade_cost)
	var busy: bool = get_tree().get_first_node_in_group("siege").active
	for id in BuildData.DEFS:
		var d: Array = BuildData.DEFS[id]["blade"]
		var own: bool = b.blades.has(id)
		var on: bool = b.blade == id
		var btn := UiStyle.button("%s%s\n%s%s" % ["✓ " if on else "", d[0], d[1], "" if on else "\nTap to carry it" if own else "\n" + (why if why != "" else BuildingData.cost_text(Config.blade_cost))],
				Color(0.6, 0.9, 0.6) if on else Color(0.95, 0.8, 0.55) if own or why == "" else Color(0.5, 0.5, 0.55), 20, Vector2(0, 104))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = on or busy or not own and why != ""
		btn.pressed.connect(func():
			if own:
				b.blade = id
			else:
				b.reforge(id)
			_rebuild())
		_box.add_child(btn)


func _left(text: String, font_size: int, col: Color) -> Label:
	var l := UiStyle.label(text, font_size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l
