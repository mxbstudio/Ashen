## Skill-Leiste umbauen – über den Knopf „Leiste umbauen“ links über der Skill-Leiste (Spiel pausiert solange).
## Ziehen und Ablegen: Feld auf Feld = tauschen · Vorrat auf Feld = einsetzen (der alte wandert in den Vorrat) ·
## Feld in den Vorrat = herausnehmen. Antippen geht weiterhin.
## Am Handy: Wischen scrollt, auch über den Karten; eine Karte kurz halten hebt sie an, dann lässt sie sich ziehen.
## Bedienung: ein Feld antippen (wird markiert), dann
##  - ein anderes Feld antippen  -> die beiden tauschen
##  - einen Skill im Vorrat antippen -> kommt in das Feld
##  - "Feld leeren" -> Skill wandert in den Vorrat
extends Control

@export var player: Node3D
@export var touch_controls: Control

var _selected := -1
const HOLD := 220                     # ms halten, bis sich eine Karte am Handy ziehen lässt

var _box: VBoxContainer
var _foot: HBoxContainer              # „Clear slot“ und „Done“, immer sichtbar unter der Liste
var _all_combos := false              # Liste zeigt auch Combos, für die noch Skills fehlen
var _held := 0                        # ms, seit wann der Finger auf einer Karte liegt
var _info: Label
var _shapes: Control   # Formen mit Asche aus dem Lager kaufen (24.12.)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	add_to_group("touch_blockers")
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.85)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 30
	scroll.offset_right = -30
	UiStyle.keep_in_column(scroll, 30)
	scroll.offset_top = 110
	scroll.offset_bottom = -150
	scroll.scroll_deadzone = 12   # ein zitternder Finger ist noch ein Tippen
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 18)
	scroll.add_child(_box)
	_foot = HBoxContainer.new()
	_foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_foot.offset_top = -134
	_foot.offset_bottom = -30
	UiStyle.keep_in_column(_foot, 30)
	_foot.add_theme_constant_override("separation", 16)
	add_child(_foot)
	_shapes = preload("res://scripts/ui/shapes_page.gd").new()
	_shapes.visible = false
	add_child(_shapes)
	_shapes.closed.connect(_rebuild)


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	_selected = -1
	_rebuild()


func close() -> void:
	visible = false
	_shapes.visible = false
	get_tree().paused = false


func _rebuild() -> void:
	for c in _box.get_children() + _foot.get_children():
		c.queue_free()
	var bar: Node = player.skill_bar
	_box.add_child(UiStyle.label("Rebuild skill bar", 42, Color(1, 0.8, 0.45)))
	var dir_text := "swinging back and forth (Pendulum)" if bar.pendulum() else "from left to right in a loop"
	_box.add_child(UiStyle.label("Runs %s. Modifiers apply to the next attack after them. " % dir_text
			+ "Mirror copies the slot before it, Oath in the last slot affects the whole round.", 22, Color(1, 1, 1, 0.6)))

	var row := HBoxContainer.new()
	_box.add_child(_combo_arcs(row))
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in bar.slots.size():
		var id: String = bar.slots[i]
		var b := _card_button(id, Vector2(0, 200), str(i + 1))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i == _selected:
			UiStyle.dress(b, UiStyle.EMBER, true)
		b.pressed.connect(_on_slot.bind(i))
		b.set_drag_forwarding(_drag.bind("slot", i), _can_drop.bind("slot", i), _drop.bind("slot", i))
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(b)
		if SkillData.SKILL_FORMS.has(id):   # 56. Chat: Reichweiten-Form, Antippen wechselt
			var fo: String = bar.form_of(id)
			var f := UiStyle.button("", Color(0.75, 0.8, 0.9), 18, Vector2(0, 180))   # 16.12.: Karte der Form
			var flv: int = bar.player.combat.form_level(id)
			var card := FormCard.make(fo, flv, Vector2.ZERO, "+%.1f s wind-up" % SkillData.form_windup(fo, flv))
			card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
			f.add_child(card)
			f.pressed.connect(_on_form.bind(id))
			col.add_child(f)
		row.add_child(col)
	_box.add_child(row)
	var shop := UiStyle.button("Buy shapes · %d ash in storage" % int(get_tree().get_first_node_in_group("fortress").amount("asche")), UiStyle.EMBER, 26, Vector2(0, 84))
	shop.pressed.connect(_open_shapes)
	_box.add_child(shop)

	_info = UiStyle.label(_info_text(), 24, Color(1, 0.9, 0.7))
	_info.custom_minimum_size = Vector2(0, 120)
	_box.add_child(_info)

	_box.add_child(_combo_section())
	_box.add_child(UiStyle.label("Stash  (drag skills here = remove)", 26, Color(1, 1, 1, 0.8)))
	var stash_panel := PanelContainer.new()
	stash_panel.add_theme_stylebox_override("panel", UiStyle.panel())
	stash_panel.custom_minimum_size = Vector2(0, 110)
	stash_panel.set_drag_forwarding(Callable(), _can_drop.bind("stash", -1), _drop.bind("stash", -1))
	stash_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var stash_box := VBoxContainer.new()
	stash_box.mouse_filter = Control.MOUSE_FILTER_PASS
	stash_panel.add_child(stash_box)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.mouse_filter = Control.MOUSE_FILTER_PASS
	if bar.stash.is_empty():
		stash_box.add_child(UiStyle.label("(empty – new skills come with each level up)", 22, Color(1, 1, 1, 0.4)))
	for j in bar.stash.size():
		var sid: String = bar.stash[j]
		var sb := _card_button(sid, Vector2(130, 180))
		sb.pressed.connect(_on_stash.bind(j))
		sb.set_drag_forwarding(_drag.bind("stash", j), _can_drop.bind("stash", j), _drop.bind("stash", j))
		grid.add_child(sb)
	stash_box.add_child(grid)
	_box.add_child(stash_panel)

	_box.add_child(_talisman_section())
	var clear := UiStyle.button("Clear slot", Color(0.7, 0.7, 0.7), 28, Vector2(0, 100))
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.disabled = _selected == -1
	clear.pressed.connect(_on_clear)
	_foot.add_child(clear)
	var done := UiStyle.button("Done", UiStyle.EMBER, 32, Vector2(0, 100), true)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.pressed.connect(close)
	_foot.add_child(done)
	UiStyle.pass_touch(_box)


func _info_text() -> String:
	if _selected == -1:
		return "%s – or tap a slot." % ("Hold a card, then drag it" if DisplayServer.is_touchscreen_available() else "Drag and drop skills")
	var id: String = player.skill_bar.slots[_selected]
	var head := "Slot %d selected.\n" % (_selected + 1)
	if id != "":
		head += "Level %d · " % player.skill_bar.level_of(id) + UiStyle.skill_text(id).replace("\n", " · ") + "\n"
		var b: String = player.skill_bar.branches.get(id, "")
		if b != "":
			head += "Branch %s: %s\n" % [SkillData.BRANCHES[id][b][0], SkillData.BRANCHES[id][b][1]]
		if SkillData.SKILL_FORMS.has(id):
			head += "Shape: %s · possible: %s\n" % [SkillData.form_name(player.skill_bar.form_of(id)),
					", ".join(SkillData.forms_for(id, player.skill_bar.run_forms.keys()).map(func(f): return SkillData.form_name(f)))]
	return head + "Now: tap another slot (swap) or a skill from the stash."


func _open_shapes() -> void:
	_shapes.bar = player.skill_bar
	_shapes.visible = true
	_shapes.refresh()


## Form-Karte unter einem Skill: nächste gekaufte Form, ohne Auswahl zum Kaufen.
func _on_form(id: String) -> void:
	if SkillData.forms_for(id, player.skill_bar.run_forms.keys()).size() < 2:
		_open_shapes()
		return
	player.skill_bar.cycle_form(id)
	_rebuild()


func _on_slot(i: int) -> void:
	if _selected == -1:
		_selected = i
	elif _selected == i:
		_selected = -1
	else:
		player.skill_bar.swap_slots(_selected, i)
		_selected = -1
	_rebuild()


func _on_stash(j: int) -> void:
	if _selected == -1:
		_info.text = "First tap a slot above, then the skill from the stash."
		return
	player.skill_bar.put_from_stash(_selected, j)
	_selected = -1
	_rebuild()


func _on_clear() -> void:
	if _selected != -1:
		player.skill_bar.clear_slot(_selected)
		_selected = -1
		_rebuild()


## Glutfäden über den Feldern: welche zwei zusammen eine Combo ergeben, mit ihrem Namen auf dem Bogen.
func _combo_arcs(row: HBoxContainer) -> Control:
	var bar: Node = player.skill_bar
	var arcs := Control.new()
	arcs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arcs.visible = range(bar.slots.size()).any(func(i: int) -> bool: return not bar.combo_at(i).is_empty())
	arcs.custom_minimum_size = Vector2(0, 64)
	arcs.draw.connect(func() -> void:
		for i in bar.slots.size():
			var next: Array = bar.combo_at(i)
			if next.is_empty() or row.get_child(next[1]).position.x < 1.0:   # noch nicht ausgelegt
				continue
			var a: Control = row.get_child(i)
			var b: Control = row.get_child(next[1])
			var from := Vector2(a.position.x + a.size.x * 0.56, 62)
			var to := Vector2(b.position.x + b.size.x * 0.44, 62)
			UiStyle.draw_thread(arcs, from, to, -26.0, 0.9)
			for p in [from, to]:
				arcs.draw_circle(p, 5.0, Color(1.0, 0.66, 0.3))
			var txt: String = SkillData.COMBOS[next[0]]["name"]
			var font: Font = preload("res://assets/ui/fonts/Ashen.otf")
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			var fs := int(24 * minf(1.0, (b.position.x - a.position.x) * 0.98 / w))
			arcs.draw_string(font, Vector2((from.x + to.x) / 2.0 - w * fs / 48.0, 26), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.8, 0.5)))
	row.sort_children.connect(arcs.queue_redraw, CONNECT_DEFERRED)
	return arcs


## Alle Combos: zuerst die in der Leiste, dann die, für die beide Skills da sind; der Rest auf Knopfdruck.
func _combo_section() -> Control:
	var bar: Node = player.skill_bar
	var active := range(bar.slots.size()).map(func(i: int) -> String: return (bar.combo_at(i) + [""])[0])
	var lists := [[], [], []]
	for k in SkillData.COMBOS:
		var c: Dictionary = SkillData.COMBOS[k]
		lists[0 if k in active else (1 if bar.owns(c["from"]) and bar.owns(c["to"]) else 2)].append(k)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.add_child(UiStyle.label("Combos  (%d of %d possible with your skills)" % [lists[0].size() + lists[1].size(), SkillData.COMBOS.size()],
			30, Color(1, 0.85, 0.55)))
	col.add_child(UiStyle.label("Place the first skill right before the second. Modifiers in between do not matter.", 22, Color(1, 1, 1, 0.6)))
	for n in 3 if _all_combos else 2:
		for k in lists[n]:
			col.add_child(_combo_row(k, n))
	var more := UiStyle.button("Show fewer" if _all_combos else "Show all %d combos" % SkillData.COMBOS.size(), Color(0.7, 0.7, 0.7), 24, Vector2(0, 72))
	more.pressed.connect(func() -> void:
		_all_combos = not _all_combos
		_rebuild())
	col.add_child(more)
	return col


## Eine Zeile: Zeichen – Glutfaden – Zeichen, daneben Name und Wirkung. state 0 = in der Leiste, 1 = möglich, 2 = Skill fehlt.
func _combo_row(k: String, state: int) -> Control:
	var c: Dictionary = SkillData.COMBOS[k]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.modulate.a = [1.0, 0.85, 0.45][state]
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(176, 84)
	pic.draw.connect(func() -> void:
		UiStyle.draw_thread(pic, Vector2(34, 66), Vector2(142, 66), 14.0, 0.9, state == 0, 0.5)
		for i in 2:
			var id: String = c[["from", "to"][i]]
			var tex := SkillData.icon(id)
			var at := Vector2(4 + 108 * i, 4)
			if tex:
				pic.draw_texture_rect(tex, Rect2(at, Vector2(60, 60)), false, SkillData.icon_tint(id))
			else:
				pic.draw_string(get_theme_default_font(), at + Vector2(-4, 38), SkillData.short_name(id), HORIZONTAL_ALIGNMENT_CENTER, 68, 18, SkillData.color(id)))
	row.add_child(pic)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	var head := UiStyle.label(c["name"], 26, Color(1.0, 0.72, 0.4) if state == 0 else Color(0.95, 0.88, 0.75))
	var pair := UiStyle.label("%s → %s" % [SkillData.DEFS[c["from"]]["name"], SkillData.DEFS[c["to"]]["name"]], 18, Color(1, 1, 1, 0.5))
	for l: Label in [head, pair, UiStyle.label(c["text"], 21, Color(1, 1, 1, 0.8))]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		words.add_child(l)
	row.add_child(words)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	for n: Control in [pic, words]:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


## Talismane: angelegte oben, alle gefundenen darunter. Antippen = an-/ablegen.
func _talisman_section() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.add_child(UiStyle.label("Talismans (%d / %d equipped)" % [player.equipped.size(), Config.talisman_slots],
			30, Color(1, 0.85, 0.55)))
	if player.talismans.is_empty():
		col.add_child(UiStyle.label("None found yet – bosses sometimes drop one.",
				22, Color(1, 1, 1, 0.45)))
		return col
	for id in player.talismans:
		var on: bool = player.equipped.has(id)
		var b := UiStyle.button("%s%s\n%s" % ["[equipped] " if on else "", TalismanData.name_of(id), TalismanData.desc_of(id)],
				Color(1, 0.8, 0.35) if on else Color(0.6, 0.6, 0.65), 20, Vector2(0, 96))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(_on_talisman.bind(id))
		col.add_child(b)
	return col


func _on_talisman(id: String) -> void:
	if not player.toggle_talisman(id):
		_info.text = "Already %d talismans equipped – remove one first." % Config.talisman_slots
		return
	_selected = -1
	_rebuild()



# --- Ziehen und Ablegen -------------------------------------------------------------

## Knopf mit Skillkarte (16.12.) für Feld und Vorrat.
func _card_button(id: String, min_size: Vector2, top := "") -> Button:
	var bar: Node = player.skill_bar
	var b := UiStyle.button("", SkillData.color(id), 18, min_size)
	var card := SkillCard.make(id, bar.level_of(id), bar.branches.get(id, ""), Vector2.ZERO, top)
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	b.add_child(card)
	b.button_down.connect(_on_hold.bind(b))
	return b


## Finger liegt auf einer Karte: nach HOLD hebt sie sich an, ab dann zieht er sie, statt zu scrollen.
func _on_hold(b: Button) -> void:
	_held = Time.get_ticks_msec()
	if not DisplayServer.is_touchscreen_available():
		return
	await get_tree().create_timer(HOLD / 1000.0).timeout
	if is_instance_valid(b) and b.button_pressed and Time.get_ticks_msec() - _held >= HOLD:
		b.pivot_offset = b.size / 2.0
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE * 1.07, 0.08)
		await b.button_up
		if is_instance_valid(b):
			b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.1)


## Ziehen beginnt: Feld („slot“) oder Vorrat („stash“). Leere Felder lassen sich nicht ziehen.
func _drag(_at: Vector2, from: String, i: int) -> Variant:
	var bar: Node = player.skill_bar
	var id: String = bar.slots[i] if from == "slot" else bar.stash[i]
	if id == "" or (DisplayServer.is_touchscreen_available() and Time.get_ticks_msec() - _held < HOLD):
		return null   # Wischen scrollt
	var preview := SkillCard.make(id, bar.level_of(id), bar.branches.get(id, ""), Vector2(130, 182))
	preview.modulate.a = 0.85
	var holder := Control.new()
	holder.add_child(preview)
	preview.position = -Vector2(65, 91)   # Vorschau unter dem Finger
	set_drag_preview(holder)
	return {"from": from, "i": i}


func _can_drop(_at: Vector2, data: Variant, to: String, _j: int) -> bool:
	if typeof(data) != TYPE_DICTIONARY or not data.has("from"):
		return false
	if to == "stash":
		return data["from"] == "slot"   # nur Felder lassen sich in den Vorrat legen
	return true


func _drop(_at: Vector2, data: Variant, to: String, j: int) -> void:
	var bar: Node = player.skill_bar
	var from: String = data["from"]
	var i: int = data["i"]
	if to == "slot":
		if from == "slot" and i != j:
			bar.swap_slots(i, j)
		elif from == "stash":
			bar.put_from_stash(j, i)
	elif to == "stash" and from == "slot":
		bar.clear_slot(i)
	_selected = -1
	_rebuild.call_deferred()
