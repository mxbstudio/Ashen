## Bewohner einteilen – überall über den Knopf „Bewohner“ oben links (Spiel pausiert solange).
## Gebäude mit − / + besetzen, Bögen (Werkzeuge: Gebäude-Menü der Werkstatt); darunter die Liste aller Bewohner zum Aufklappen
## (kompakte Zeilen, Antippen zeigt Einzelheiten). Zonen draußen gehen nur selbstständige Helfer (51. Chat).
extends Control


@export var player: Node3D
@export var fortress: Node3D
@export var touch_controls: Control

var _open_button: Button
var _box: VBoxContainer
var _list_open := false      # Liste aller Bewohner aufgeklappt? (beim Öffnen immer zu)
var _detail := ""            # Name des Bewohners, dessen Einzelheiten aufgeklappt sind


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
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
	_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_box)
	UiStyle.done_button(self, "Done", close)
	# Knopf "Bewohner" oben links neben "Leiste" – überall erreichbar
	_open_button = UiStyle.icon_button("residents", "Residents" + UiStyle.key_hint("B"))
	_open_button.pressed.connect(open)
	_open_button.visible = false
	add_sibling.call_deferred(_open_button)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var show: bool = player.is_alive() and not visible and not get_tree().paused
	if _open_button.visible != show:
		_open_button.visible = show
	UiStyle.place_in_row(_open_button, 1)


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	_list_open = true
	_detail = ""
	_rebuild()


func close() -> void:
	visible = false
	get_tree().paused = false


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	var total: int = fortress.residents.size()
	var free: int = fortress.labor.free_count()
	_box.add_child(UiStyle.label("Residents", 44, Color(1, 0.85, 0.6)))
	_box.add_child(UiStyle.label("Residents: %d · free: %d" % [total, free], 28,
			UiStyle.BONE))
	var h: Dictionary = fortress.labor.helpers()
	if not h.is_empty():
		var parts := []
		for k in h:
			parts.append("%d %s" % [h[k], {"wood": "Wood", "food": "Food", "stone": "Stone"}[k]])
		_box.add_child(UiStyle.label("of whom helping on their own: " + ", ".join(parts), 20, Color(UiStyle.BONE, 0.6)))
	# 19.12. (Max): reine Liste – wer, was er denkt, wo er arbeitet. Besetzen geht im Menü des Gebäudes.
	_box.add_child(UiStyle.label("Who works where is set in each building's menu. Free residents help wherever storage "
			+ "needs something.", 20, Color(1, 1, 1, 0.6)))
	_box.add_child(_bow_row())
	_box.add_child(_people())
	UiStyle.pass_touch(_box)


## Bögen: wie viele gebaut, wie viele Bewohner tragen einen (freie Bögen holen sie sich selbst).
func _bow_row() -> Control:
	var l := UiStyle.label("Bows: %d made, %d of %d residents carry one – %s" % [fortress.defense.bows_total(),
			fortress.defense.armed_count(), fortress.residents.size(),
			"Workshop is making more" if _has_workshop() else "Build a workshop to make bows"], 20, Color(UiStyle.BONE, 0.6))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _has_workshop() -> bool:
	for b in fortress.buildings:
		if b.kind == "workshop" and b.built:
			return true
	return false


## Die Leute: einklappbar (Wunsch Max, 51. Chat). Je Bewohner eine Zeile – Name, Arbeit, Zustand, Stimmung;
## Antippen klappt Eigenschaften, Können, Ausrüstung und Verbindungen auf.
func _people() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var avg: float = fortress.average_mood()
	var head := UiStyle.button("%s  All residents (%d) – mood Ø %d (%s)" % ["▾" if _list_open else "▸",
			fortress.residents.size(), roundi(avg), ResidentData.mood_word(avg)], Color(1, 0.75, 0.4), 24, Vector2(0, 70))
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.pressed.connect(func(): _list_open = not _list_open; _rebuild())
	col.add_child(head)
	if not _list_open:
		return col
	for r in fortress.residents:
		col.add_child(_person_row(r))
		if _detail == r.res_name:
			col.add_child(_person_detail(r))
			if r.rank() == 2:
				col.add_child(_forge_button(r))
			if not r.is_child() and r.mind.rest_day < fortress.day and fortress.phase(r.shift()) == "work":
				col.add_child(_rest_button(r))
	for a in fortress.livestock.away:
		var what: String = "searching " + Livestock.SEARCH_NAMES[a[2]] if a.size() > 2 else "out in the darkness"
		col.add_child(_small("%s – %s …" % [a[0].get("name", "?"), what], Color(0.7, 0.7, 0.85)))
	if not fortress.life.graves.is_empty():
		var names: Array = fortress.life.graves.map(func(g): return str(g[0]))
		col.add_child(_small("Graves (%d): %s" % [names.size(), ", ".join(names)], Color(0.7, 0.7, 0.75)))
	col.add_child(_small("Daily routine: work – free time – night's rest, each a bit earlier or later; in the Tavern and "
			+ "Charcoal Pit, one takes the night shift from 2 workers on. In their free time they eat, look after their own "
			+ "house, train and sit by the fire – couples form, and couples with a house have children. Mood "
			+ "up: fed, rested, house, partner, children, safe fire, preacher, something achieved; down: hunger, fatigue, "
			+ "fear, the dead, the hero's madness. They remember what you do: whom you save, which promises you keep. "
			+ "Family and friends look after those who suffer, and so can you: stay close to them for a moment.", Color(1, 1, 1, 0.5), 18))
	return col


## Eine Zeile: Bild, Name und Rang, darunter Arbeit und Zustand, rechts die Stimmung als Wort mit Linie. Die ganze Zeile ist ein Knopf.
func _person_row(r: Node3D) -> Control:
	var is_open: bool = _detail == r.res_name
	var b := UiStyle.button("", Color(1, 1, 1) if is_open else Color(0.55, 0.55, 0.6), 20, Vector2(0, 104))
	b.clip_contents = true
	b.pressed.connect(func(): _detail = "" if is_open else r.res_name; _rebuild())
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_right = -16
	row.offset_bottom = -2
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	row.add_child(UiStyle.picture("koepfe/" + ResidentData.look(r.res_name, r.traits, r.is_child()), Vector2(120, 0), 0.25, 1.2))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 2.6
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var work: String = ("now: " + r.activity) if r.state == 9 and r.activity != "" else ("child" if r.is_child() else _job_text(r))
	var needs: bool = r.satiety < 25.0 or r.refuses()
	for t in [[r.res_name + (" · " + r.RANKS[r.rank()] if r.rank() > 1 else ""), 25, UiStyle.EMBER if r.forged else Color(1, 0.9, 0.74)],
			[work + " · " + _state_text(r), 18, Color(0.9, 0.42, 0.24) if needs else Color(UiStyle.BONE, 0.65)]]:
		var l := UiStyle.label(t[0], t[1], t[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(l)
	var m := _cell(row, ResidentData.mood_word(r.mood), 1.0, Color(UiStyle.BONE, 0.8))
	m.add_theme_font_size_override("font_size", 18)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	m.draw.connect(func() -> void:
		var y := m.size.y * 0.5 + 20.0
		m.draw_rect(Rect2(0, y, m.size.x, 2), Color(UiStyle.BONE, 0.15))
		var w: float = m.size.x * clampf(r.mood / 100.0, 0.0, 1.0)
		m.draw_rect(Rect2(0, y, w, 2), UiStyle.EMBER if r.mood >= 35.0 else Color(0.7, 0.12, 0.08)))
	return b


func _cell(row: HBoxContainer, text: String, ratio: float, c: Color) -> Label:
	var l := UiStyle.label(text, 19, c)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.size_flags_stretch_ratio = ratio
	row.add_child(l)
	return l


## Das Wichtigste in kurz: Hunger, Pause/Schlaf, kein Haus, Trauer, Angst.
func _state_text(r: Node3D) -> String:
	var parts := ["fed" if r.satiety >= 60.0 else ("hungry" if r.satiety >= 25.0 else "starving!")]
	if r.grief > 0.0:
		parts.append("grieving")
	elif r.mad_stage() > 0:
		parts.append(r.MAD[r.mad_stage()])
	elif r.refuses():
		parts.append("is afraid")
	elif r.routine.sleep_text() != "":
		parts.append(r.routine.sleep_text())
	elif r.on_break:
		parts.append("Break")
	else:
		parts.append("%d %%" % roundi(r.energy))
	return " · ".join(parts)


## Einzelheiten unter der Zeile (aufgeklappt).
func _person_detail(r: Node3D) -> Control:
	var lines := ["\"%s\"" % r.duty.thought_text()]   # 19.12.: was er gerade denkt
	var traits := []
	for t in r.traits:
		traits.append("%s (%s)" % [ResidentData.trait_name(t), ResidentData.trait_desc(t)])
	if not traits.is_empty():
		lines.append(", ".join(traits))
	if r.forged:
		lines.append("Emberforged: %d× health, %d× damage, works %d %% faster, knows no fear" % [Config.forged_hp, Config.forged_damage,
				roundi((Config.forged_work - 1.0) * 100)])
	elif r.rank() == 2:
		lines.append("Proven: +%d %% health. Can be forged in embers" % roundi((Config.proven_hp - 1.0) * 100))
	elif not r.is_child():
		lines.append("Newcomer: becomes Proven at level %d in any skill" % Config.proven_level)
	var more := ["Energy %d %%" % roundi(r.energy)]
	if r.shift_text() != "":
		more.append(r.shift_text())   # 52. Chat: Frühaufsteher, Langschläfer, Nachtschicht
	if r.house:
		more.append("House (stock %d)" % int(r.pantry))
	elif not r.is_child():
		more.append("no house (build or upgrade a housing hex)")
	if not r.meals.is_empty():
		more.append("Variety %d/%d%s" % [r.diet_sorts(), Config.diet_meals,
				(" (+%d energy per meal)" % roundi(r.diet_bonus() * Config.diet_energy)) if r.diet_bonus() > 0 else ""])
	if r.madness >= 5.0:
		more.append("Madness %d (too many mushrooms)" % roundi(r.madness))
	if r.mind.feel_text() != "":
		more.append(r.mind.feel_text())
	if r.bond_name != "":
		more.append("%s: %s" % [r.bond_kind, r.bond_name])
	lines.append(" · ".join(more))
	if r.mind.opinion_text() != "" and not r.is_child():
		lines.append(r.mind.opinion_text())
	if r.mind.memory_text() != "":
		lines.append(r.mind.memory_text())
	if r.mind.cover_day == fortress.day:
		lines.append("Works for %s today, who needs rest" % r.mind.cover_for)
	elif r.mind.rest_day == fortress.day:
		lines.append("Has the day off")
	if r.mind.suffers() and not r.is_child():
		lines.append("%s is with them" % r.mind.helper.res_name if r.mind.is_helped() else "Needs someone. Stay close for a moment, or give them a day of rest")
	var gear := []
	if not r.wgear.is_empty():
		gear.append("carries: " + r.body.wgear_text())
	if r.has_dagger:
		gear.append("Stone Dagger")
	elif r.dagger_wood + r.dagger_stone > 0:
		gear.append("Dagger: %s ready" % ("Wood" if r.dagger_wood > 0 else "Stone"))
	var sk: String = r.skills_text()
	if sk != "":
		gear.append("skills: " + sk)
	if not gear.is_empty():
		lines.append(" · ".join(gear))
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiStyle.panel())
	var l := _small("\n".join(lines), Color(1, 1, 1, 0.8))
	pc.add_child(l)
	return pc


## Glut-Ritual: Der Held gibt am Lagerfeuer Erfahrung her, der Bewohner wird Emberforged.
func _forge_button(r: Node3D) -> Control:
	var block: String = r.duty.forge_block()
	var b := UiStyle.button("Forge in embers (%d of your experience)" % r.duty.forge_cost() + ("" if block == "" else "\n" + block),
			Color(1, 0.5, 0.2), 22, Vector2(0, 70))
	b.disabled = block != ""
	b.pressed.connect(func(): close(); r.duty.start_forge())
	return b


## 30.12.: freier Tag. Der Bewohner arbeitet heute nicht mehr und erholt sich.
func _rest_button(r: Resident) -> Control:
	var b := UiStyle.button("Give %s the rest of the day off\nno work until tomorrow, calms and is remembered" % r.res_name, Color(0.75, 0.85, 0.7), 22, Vector2(0, 70))
	b.pressed.connect(func(): r.mind.give_rest(); _rebuild())
	return b


func _small(text: String, c: Color, size := 19) -> Label:
	var l := UiStyle.label(text, size, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _job_text(r: Node3D) -> String:
	if r.job:
		var role: String = r.job.staff.role_name(r)   # 56. Chat: Rolle am Gebäude
		return r.job.display_name() + (" · " + role if role != "" else "")
	if r.auto_job:
		return "helps: " + {"wood": "Wood", "food": "Food", "stone": "Stone"}.get(r.zone_kind, "")
	return "free"
