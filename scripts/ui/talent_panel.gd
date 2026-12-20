## Ausrüstung (Wunsch Max, 2.12.): Ausrüstung des Helden (6 Plätze) aus der Schmiede, Ausrüstung für Wachen und Runen.
## Knopf „Ausrüstung“ oben (Taste K). 28. Chat: Talentbaum entfernt.
## Jede Heldenstufe gibt 1 Talentpunkt. Pausiert das Spiel, solange es offen ist.
extends Control

@export var player: Node3D
@export var fortress: Node3D
@export var touch_controls: Control

var _open_button: Button
var _box: VBoxContainer
var _pick_slot := ""               # Platz, für den gerade eine Rune gewählt wird
var _confirm := ""                 # verborgene Rune: erst nochmal tippen, dann zerfällt sie
const GlyphScript := preload("res://scripts/ui/rune_glyph.gd")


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
	var done := UiStyle.button("Done", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
	done.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	done.offset_left = 24
	done.offset_right = -24
	UiStyle.keep_in_column(done, 24)
	done.offset_top = -130
	done.offset_bottom = -30
	done.pressed.connect(close)
	add_child(done)
	_open_button = UiStyle.button("Gear" + UiStyle.key_hint("K"), Color(0.75, 0.7, 1.0), 18, Vector2(130, 54))
	_open_button.add_to_group("touch_blockers")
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
	_rebuild()


func close() -> void:
	visible = false
	get_tree().paused = false


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	_gear_rows()
	_rune_rows()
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
			text = "%s\nordered from the %s – tap to cancel" % [head, GearData.SHOP_NAMES[d["shop"]]]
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
		if why == "equipped":
			_socket_row(slot)
	_box.add_child(UiStyle.label("The workshop makes ordered pieces before its usual goods. Once a piece is in storage, "
			+ "the hero puts it on.", 20, Color(1, 1, 1, 0.55)))



## ---------------------------------------------------------------- Runen (zehnter Chat)
func _glyph(id: String, sz: float) -> Control:
	var g := Control.new()
	g.set_script(GlyphScript)
	g.rune_id = id
	g.custom_minimum_size = Vector2(sz, sz)
	return g


## Fassungen eines angelegten Teils (oder sein Runenwort).
func _socket_row(slot: String) -> void:
	if player.words.has(slot):
		var w: Dictionary = RuneData.WORDS[player.words[slot]]
		var l := UiStyle.label("    Runeword “%s”: %s" % [w["name"], RuneData.fx_text(w["fx"])], 21, Color(1, 0.8, 0.35))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_box.add_child(l)
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var filled: Array = player.sockets.get(slot, [])
	for i in RuneData.SOCKETS[slot]:
		var b: Button
		if i < filled.size():
			var e: Dictionary = filled[i]
			var id: String = e["id"]
			var key := "%s:%d" % [slot, i]
			var t := RuneData.name_of(id)
			if int(e["left"]) > 0:
				t += " (%d)" % int(e["left"])
			if _confirm == key:
				t = "destroy?"
			b = UiStyle.button(t, RuneData.TIER_COLORS[RuneData.tier(id)], 20, Vector2(0, 64))
			b.tooltip_text = RuneData.fx_text(RuneData.fx(id, slot))
			var gl := _glyph(id, 40)
			gl.position = Vector2(6, 12)
			b.add_child(gl)
			b.pressed.connect(func():
				if RuneData.is_hidden(id) and _confirm != key:
					_confirm = key
				else:
					_confirm = ""
					player.unsocket_rune(slot, i)
				_rebuild())
		else:
			b = UiStyle.button("+ Rune", Color(0.55, 0.55, 0.6) if _pick_slot != slot else Color(1, 0.9, 0.5), 20, Vector2(0, 64))
			b.disabled = player.runes.is_empty()
			b.pressed.connect(func():
				_pick_slot = "" if _pick_slot == slot else slot
				_confirm = ""
				_rebuild())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_box.add_child(row)
	if _pick_slot == slot:
		var hint := UiStyle.label("Which rune? (%s)" % ("Attack" if RuneData.is_attack_slot(slot) else "Defense"), 20, Color(1, 0.9, 0.5))
		_box.add_child(hint)
		for id in _bag_order():
			var b := UiStyle.button("%s ×%d – %s" % [RuneData.name_of(id), player.rune_count(id), RuneData.fx_text(RuneData.fx(id, slot))],
					RuneData.TIER_COLORS[RuneData.tier(id)], 20, Vector2(0, 60))
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func():
				if player.socket_rune(slot, id):
					Sfx.play("pickup", 0.0, 0.0)
				if player.free_sockets(slot) <= 0 or player.runes.is_empty():
					_pick_slot = ""
				_rebuild())
			_box.add_child(b)


func _bag_order() -> Array:
	var out := []
	for id in RuneData.ORDER + RuneData.HIDDEN:
		if player.rune_count(id) > 0:
			out.append(id)
	return out


func _rune_rows() -> void:
	var h := UiStyle.label("Rune Pouch", 30, Color(1, 0.75, 0.4))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h)
	var bag := _bag_order()
	if bag.is_empty():
		_box.add_child(UiStyle.label("No runes yet. They hide in ruins and rarely drop from bosses.", 20, Color(1, 1, 1, 0.55)))
	var alch: bool = fortress.has_built("smithy")   # 28. Chat: Verschmelzen in der Schmiede (Alchemist entfernt)
	for id in bag:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_glyph(id, 54))
		var txt := "%s ×%d  (%s)\n%s" % [RuneData.name_of(id), player.rune_count(id), RuneData.TIER_NAMES[RuneData.tier(id)],
				RuneData.both_text(id)]
		if RuneData.is_hidden(id):
			txt += "\nlasts %d siege(s), removing = crumbles" % int(RuneData.DEFS[id]["wear"])
		var l := UiStyle.label(txt, 19, RuneData.TIER_COLORS[RuneData.tier(id)])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var nxt := RuneData.next_of(id)
		if nxt != "" and player.rune_count(id) >= 3:
			var fb := UiStyle.button("3 → 1 %s" % RuneData.name_of(nxt), Color(0.6, 0.9, 0.7) if alch else Color(0.5, 0.5, 0.55), 18, Vector2(150, 60))
			fb.disabled = not alch
			fb.tooltip_text = "fuse at the smithy" if alch else "build a smithy first (upgrade the workshop)"
			fb.pressed.connect(func():
				if player.fuse_runes(id):
					Sfx.play("levelup", 0.0, 0.0)
				_rebuild())
			row.add_child(fb)
		_box.add_child(row)
	_box.add_child(UiStyle.label("Fusing (with a smithy): 3 identical runes → 1 of the next. Order: "
			+ " → ".join(RuneData.ORDER.map(func(r): return RuneData.name_of(r))) + ". Some runes don't reveal themselves to everyone …",
			18, Color(1, 1, 1, 0.5)))
	var h2 := UiStyle.label("Runewords (at the smith)", 30, Color(1, 0.75, 0.4))
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h2)
	for wid in RuneData.WORDS:
		var w: Dictionary = RuneData.WORDS[wid]
		var why: String = fortress.crafting.word_blocker(wid)
		var made := false
		for o in fortress.crafting.gear_orders:
			if o.get("word", "") == wid and o["made"]:
				made = true
		var head := "%s (%s): %s\n%s" % [w["name"], GearData.DEFS[w["slot"]]["name"], RuneData.word_runes_text(wid),
				RuneData.fx_text(w["fx"])]
		var col := Color(0.8, 0.75, 1.0)
		var text := head + "\norder from the smith: runes + 2 iron + 1 charcoal"
		if why == "forged in":
			text = "✓ " + head
			col = Color(0.6, 0.9, 0.6)
		elif made:
			text = head + "\ndone – being taken to storage"
			col = Color(1, 0.85, 0.5)
		elif why == "ordered":
			text = head + "\nordered from the smith – tap to cancel (runes returned)"
			col = Color(1, 0.85, 0.5)
		elif why != "":
			text = head + "\n" + why
			col = Color(0.5, 0.5, 0.55)
		var b := UiStyle.button(text, col, 19, Vector2(0, 92))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = made or (why != "" and why != "ordered")
		b.pressed.connect(func():
			if fortress.crafting.word_blocker(wid) == "ordered":
				fortress.crafting.cancel_word(wid)
			else:
				fortress.crafting.order_word(wid)
			_rebuild())
		_box.add_child(b)
	_box.add_child(UiStyle.label("A runeword uses up its runes and stays in the piece. Order matters. "
			+ "Single runes in the piece return to the pouch when ordering.", 18, Color(1, 1, 1, 0.5)))
