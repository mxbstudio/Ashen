## Talente (Wunsch Max, 2.12.): Talentbaum des Helden und Ausrüstung (6 Plätze) aus den Werkstätten. Knopf „Talente“ oben (Taste K).
## Jede Heldenstufe gibt 1 Talentpunkt. Pausiert das Spiel, solange es offen ist.
extends Control

@export var player: Node3D
@export var fortress: Node3D
@export var touch_controls: Control

var _open_button: Button
var _box: VBoxContainer
var _tab := 0                      # 0 Talente, 1 Ausrüstung & Runen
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
	var done := UiStyle.button("Fertig", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
	done.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	done.offset_left = 24
	done.offset_right = -24
	UiStyle.keep_in_column(done, 24)
	done.offset_top = -130
	done.offset_bottom = -30
	done.pressed.connect(close)
	add_child(done)
	_open_button = UiStyle.button("Talente" + UiStyle.key_hint("K"), Color(0.75, 0.7, 1.0), 18, Vector2(130, 54))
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
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	for i in 2:
		var tb := UiStyle.button(["Talente", "Ausrüstung & Runen"][i], Color(0.8, 0.75, 1.0) if _tab == i else Color(0.5, 0.5, 0.58),
				26, Vector2(0, 70))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func():
			_tab = i
			_pick_slot = ""
			_confirm = ""
			_rebuild())
		tabs.add_child(tb)
	_box.add_child(tabs)
	if _tab == 1:
		_gear_rows()
		_watch_rows()
		_rune_rows()
		UiStyle.pass_touch(_box)
		return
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
		if why == "angelegt":
			_socket_row(slot)
	_box.add_child(UiStyle.label("Bestellte Teile fertigt die Werkstatt vor ihrer üblichen Ware. Liegt ein Teil im Lager, "
			+ "legt der Held es an.", 20, Color(1, 1, 1, 0.55)))



## Ausrüstung für Patrouillen und Wachen (Wunsch Max, 15. Chat): Stückzahl bestellen (+1 / −1).
func _watch_rows() -> void:
	var h := UiStyle.label("Ausrüstung für Patrouillen und Wachen", 30, Color(1, 0.75, 0.4))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h)
	for g in GearData.WATCH:
		var d: Dictionary = GearData.WATCH[g]
		var shop: String = d["shop"]
		var has_shop: bool = fortress.has_built(shop)
		var ordered := int(fortress.watch_orders.get(g, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var info := "%s: %s – %s\n%s · im Lager %d · getragen %d%s" % [d["name"], GearData.watch_effect_text(g),
				GearData.watch_cost_text(g), GearData.SHOP_NAMES[shop], int(fortress.amount(g)), fortress.watch_worn(g),
				(" · bestellt %d" % ordered) if ordered > 0 else ""]
		if not has_shop:
			info += " · erst %s bauen" % GearData.SHOP_NAMES[shop]
		var l := UiStyle.label(info, 20, Color(1, 0.85, 0.5) if ordered > 0 else (Color(0.75, 0.8, 0.9) if has_shop else Color(0.5, 0.5, 0.55)))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		for step in [-1, 1]:
			var b := UiStyle.button("−1" if step < 0 else "+1", Color(0.7, 0.75, 0.85), 24, Vector2(76, 70))
			b.disabled = (step < 0 and ordered <= 0) or (step > 0 and not has_shop)
			b.pressed.connect(func():
				fortress.order_watch(g, step)
				_rebuild())
			row.add_child(b)
		_box.add_child(row)
	_box.add_child(UiStyle.label("Patrouillen nehmen sich, was im Lager liegt, bevor sie hinausgehen; Wachen am Tor nehmen, was übrig ist, "
			+ "und geben es nach der Belagerung zurück. Stirbt einer, bleibt jedes Teil zu %d %% liegen – Träger sammeln es bei Tag ein."
			% roundi(Config.watch_drop_chance * 100), 20, Color(1, 1, 1, 0.55)))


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
		var l := UiStyle.label("    Runenwort „%s“: %s" % [w["name"], RuneData.fx_text(w["fx"])], 21, Color(1, 0.8, 0.35))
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
				t = "zerstören?"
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
		var hint := UiStyle.label("Welche Rune? (%s)" % ("Angriff" if RuneData.is_attack_slot(slot) else "Schutz"), 20, Color(1, 0.9, 0.5))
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
	var h := UiStyle.label("Runenbeutel", 30, Color(1, 0.75, 0.4))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h)
	var bag := _bag_order()
	if bag.is_empty():
		_box.add_child(UiStyle.label("Noch keine Runen. Sie stecken in Ruinen, fallen von Gegnern und Bossen und leuchten an "
				+ "Runensteinen draußen vor der Mauer.", 20, Color(1, 1, 1, 0.55)))
	var alch: bool = fortress.has_built("alchemist")
	for id in bag:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_glyph(id, 54))
		var txt := "%s ×%d  (%s)\n%s" % [RuneData.name_of(id), player.rune_count(id), RuneData.TIER_NAMES[RuneData.tier(id)],
				RuneData.both_text(id)]
		if RuneData.is_hidden(id):
			txt += "\nhält %d Belagerung(en), herausnehmen = zerfällt" % int(RuneData.DEFS[id]["wear"])
		var l := UiStyle.label(txt, 19, RuneData.TIER_COLORS[RuneData.tier(id)])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var nxt := RuneData.next_of(id)
		if nxt != "" and player.rune_count(id) >= 3:
			var fb := UiStyle.button("3 → 1 %s" % RuneData.name_of(nxt), Color(0.6, 0.9, 0.7) if alch else Color(0.5, 0.5, 0.55), 18, Vector2(150, 60))
			fb.disabled = not alch
			fb.tooltip_text = "verschmelzen beim Alchemisten" if alch else "erst Alchemist bauen"
			fb.pressed.connect(func():
				if player.fuse_runes(id):
					Sfx.play("levelup", 0.0, 0.0)
				_rebuild())
			row.add_child(fb)
		_box.add_child(row)
	_box.add_child(UiStyle.label("Verschmelzen (mit Alchemist): 3 gleiche Runen → 1 der nächsten. Reihe: "
			+ " → ".join(RuneData.ORDER.map(func(r): return RuneData.name_of(r))) + ". Manche Runen zeigen sich nicht jedem …",
			18, Color(1, 1, 1, 0.5)))
	var h2 := UiStyle.label("Runenwörter (beim Schmied)", 30, Color(1, 0.75, 0.4))
	h2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_box.add_child(h2)
	for wid in RuneData.WORDS:
		var w: Dictionary = RuneData.WORDS[wid]
		var why: String = fortress.word_blocker(wid)
		var made := false
		for o in fortress.gear_orders:
			if o.get("word", "") == wid and o["made"]:
				made = true
		var head := "%s (%s): %s\n%s" % [w["name"], GearData.DEFS[w["slot"]]["name"], RuneData.word_runes_text(wid),
				RuneData.fx_text(w["fx"])]
		var col := Color(0.8, 0.75, 1.0)
		var text := head + "\nbeim Schmied bestellen: Runen + 2 Eisen + 1 Holzkohle"
		if why == "eingeschmiedet":
			text = "✓ " + head
			col = Color(0.6, 0.9, 0.6)
		elif made:
			text = head + "\nfertig – wird ins Lager gebracht"
			col = Color(1, 0.85, 0.5)
		elif why == "bestellt":
			text = head + "\nbestellt beim Schmied – tippen zum Abbestellen (Runen zurück)"
			col = Color(1, 0.85, 0.5)
		elif why != "":
			text = head + "\n" + why
			col = Color(0.5, 0.5, 0.55)
		var b := UiStyle.button(text, col, 19, Vector2(0, 92))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = made or (why != "" and why != "bestellt")
		b.pressed.connect(func():
			if fortress.word_blocker(wid) == "bestellt":
				fortress.cancel_word(wid)
			else:
				fortress.order_word(wid)
			_rebuild())
		_box.add_child(b)
	_box.add_child(UiStyle.label("Ein Runenwort verbraucht seine Runen und bleibt im Teil. Die Reihenfolge zählt. "
			+ "Einzelne Runen im Teil kommen beim Bestellen zurück in den Beutel.", 18, Color(1, 1, 1, 0.5)))
