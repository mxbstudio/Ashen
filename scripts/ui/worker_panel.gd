## Bewohner einteilen – überall über den Knopf „Bewohner“ oben links (Spiel pausiert solange).
## Gebäude mit − / + besetzen, Fokus, Werkzeuge, Bögen; darunter die Liste aller Bewohner zum Aufklappen
## (kompakte Zeilen, Antippen zeigt Einzelheiten). Zonen draußen gehen nur selbstständige Helfer (51. Chat).
extends Control

const FocusMatrixScript := preload("res://scripts/ui/focus_matrix.gd")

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
	_box.add_theme_constant_override("separation", 10)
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
	# Knopf "Bewohner" oben links neben "Leiste" – überall erreichbar
	_open_button = UiStyle.button("Bewohner" + UiStyle.key_hint("B"), Color(0.6, 0.9, 0.7), 18, Vector2(130, 54))
	_open_button.add_to_group("touch_blockers")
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
	_list_open = false
	_detail = ""
	_rebuild()


func close() -> void:
	visible = false
	get_tree().paused = false


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	var total: int = fortress.residents.size()
	var free: int = fortress.free_count()
	_box.add_child(UiStyle.label("Bewohner einteilen", 40, Color(0.7, 1, 0.8)))
	_box.add_child(UiStyle.label("Bewohner: %d · frei: %d" % [total, free], 28,
			Color(0.6, 1, 0.6) if free > 0 else Color(1, 0.9, 0.7)))
	var h: Dictionary = fortress.helpers()
	if not h.is_empty():
		var parts := []
		for k in h:
			parts.append("%d %s" % [h[k], {"wood": "Holz", "food": "Nahrung", "stone": "Stein"}[k]])
		_box.add_child(UiStyle.label("davon helfen selbstständig: " + ", ".join(parts), 22, Color(0.7, 0.95, 0.7)))
	_box.add_child(UiStyle.label("Freie Bewohner besetzen offene Gebäudeplätze von selbst und helfen sonst, wo das "
			+ "Lager etwas braucht. Gebäude ruhen, solange ihr Lager voll ist. Bei Belagerung kommen alle heim.", 20,
			Color(1, 1, 1, 0.6)))
	_box.add_child(_priority_row())
	_box.add_child(_bow_row())
	_box.add_child(_tools())
	_box.add_child(_section("Gebäude"))
	var any := false
	for b in fortress.buildings:
		if b.built and b.needs_worker():
			any = true
			_box.add_child(_building_row(b, free))
	if not any:
		_box.add_child(UiStyle.label("Noch keine Gebäude mit Arbeitsplätzen gebaut.", 22, Color(1, 1, 1, 0.5)))
	_box.add_child(_people())
	UiStyle.pass_touch(_box)


## Fokus-Matrix (Wunsch Max, ersetzt die Vorrang-Knöpfe): Punkte im Netz ziehen – außen = wichtiger.
## Darunter die Mindestwerte: fällt ein Vorrat darunter, holen freie Helfer zuerst das.
func _priority_row() -> Control:
	var v := VBoxContainer.new()
	var t := UiStyle.label("Fokus – worauf achten die Bewohner?", 26, Color(1, 0.85, 0.5))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t)
	var m := Control.new()
	m.set_script(FocusMatrixScript)
	m.fortress = fortress
	v.add_child(m)
	var share := UiStyle.label("", 21, Color(0.75, 1, 0.8))
	v.add_child(share)
	var upd := func():
		var sh: Dictionary = fortress.focus_shares()
		if sh.is_empty():
			share.text = "Ausgewogen – die Bewohner verteilen sich nach Bedarf."
		else:
			var parts := []
			for k in fortress.FOCUS_KEYS:
				if sh[k] >= 0.01:
					parts.append("%s %d %%" % [fortress.FOCUS_NAMES[k], roundi(sh[k] * 100.0)])
			share.text = " · ".join(parts)
	upd.call()
	m.changed.connect(upd)
	v.add_child(UiStyle.label("Punkt nach außen ziehen = wichtiger, Mitte = egal, Doppeltipp = ausgewogen. "
			+ "Es zählt nur das Verhältnis.", 19, Color(1, 1, 1, 0.55)))
	var mt := UiStyle.label("Mindestvorrat – darunter holen freie Helfer zuerst das", 24, Color(1, 0.85, 0.5))
	mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(mt)
	for k in fortress.MINIMUM_KEYS:
		v.add_child(_minimum_row(k))
	return v


func _minimum_row(k: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var have: float = {"holz": fortress.wood, "nahrung": fortress.food, "stein": fortress.stone}[k]
	var m: int = fortress.minimum[k]
	var low: bool = fortress.below_minimum(k)
	var name: String = {"holz": "Holz", "nahrung": "Nahrung", "stein": "Stein"}[k]
	var l := UiStyle.label("%s: mind. %s (da: %d)%s" % [name, str(m) if m > 0 else "aus", int(have), " – wird geholt" if low else ""],
			22, Color(1, 0.6, 0.5) if low else Color(1, 1, 1, 0.85))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var step := 5 if k == "stein" else 10
	var minus := UiStyle.button("−", Color(0.9, 0.6, 0.45), 28, Vector2(72, 60))
	minus.disabled = m <= 0
	minus.pressed.connect(func(): fortress.set_minimum(k, m - step); _rebuild())
	row.add_child(minus)
	var plus := UiStyle.button("+", Color(0.6, 1, 0.6), 28, Vector2(72, 60))
	plus.pressed.connect(func(): fortress.set_minimum(k, m + step); _rebuild())
	row.add_child(plus)
	return row


func _section(text: String) -> Label:
	var l := UiStyle.label(text, 30, Color(1, 0.75, 0.4))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


## Gebäude: Arbeiter mit − / + (höchstens so viele, wie es Plätze gibt).
func _building_row(b: Node3D, free: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var places := "1 Platz" if b.capacity() == 1 else "%d Plätze" % b.capacity()
	var title := "   %s (%s)" % [b.display_name(), places]
	if b.roles_text() != "":
		title += "\n   %s" % b.roles_text()
	if b.resting:
		title += "\n   ruht – %s" % b.rest_reason()
	var name := UiStyle.label(title, 24)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var minus := UiStyle.button("−", Color(1, 0.6, 0.4), 34, Vector2(80, 70))
	var count: int = b.wanted_workers() if b.resting else b.workers.size()
	minus.disabled = count <= 0
	minus.pressed.connect(func(): fortress.change_building_workers(b, -1); _rebuild())
	row.add_child(minus)
	var val := UiStyle.label(str(count), 28, Color(1, 0.9, 0.6) if not b.resting else Color(0.6, 0.6, 0.7))
	val.custom_minimum_size = Vector2(70, 0)
	row.add_child(val)
	var plus := UiStyle.button("+", Color(0.5, 0.9, 0.5), 34, Vector2(80, 70))
	plus.disabled = free <= 0 or count >= b.capacity()
	plus.pressed.connect(func(): fortress.change_building_workers(b, 1); _rebuild())
	row.add_child(plus)
	return row


## Bögen: wie viele gebaut, wie viele Bewohner tragen einen (freie Bögen holen sie sich selbst).
func _bow_row() -> Control:
	var l := UiStyle.label("Bögen: %d gebaut, %d von %d Bewohnern tragen einen – %s" % [fortress.bows_total(),
			fortress.armed_count(), fortress.residents.size(),
			"Werkstatt baut weitere" if _has_workshop() else "Werkstatt bauen, um Bögen herzustellen"], 22, Color(0.9, 0.8, 1.0))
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
	var head := UiStyle.button("%s  Alle Bewohner (%d) – Stimmung Ø %d (%s)" % ["▾" if _list_open else "▸",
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
	for a in fortress.away:
		var what: String = "sucht " + fortress.SEARCH_NAMES[a[2]] if a.size() > 2 else "unterwegs in der Dunkelheit"
		col.add_child(_small("%s – %s …" % [a[0].get("name", "?"), what], Color(0.7, 0.7, 0.85)))
	if not fortress.graves.is_empty():
		var names: Array = fortress.graves.map(func(g): return str(g[0]))
		col.add_child(_small("Gräber (%d): %s" % [names.size(), ", ".join(names)], Color(0.7, 0.7, 0.75)))
	col.add_child(_small("Tagesablauf: Arbeit – Freizeit – Nachtruhe, jeder etwas früher oder später; in Wirtshaus, Wachstube und "
			+ "Köhlerei übernimmt ab 2 Arbeitern einer die Nachtschicht. In der Freizeit essen sie, sorgen fürs eigene "
			+ "Haus, trainieren und sitzen am Feuer – daraus werden Paare, Paare mit Haus bekommen Kinder. Stimmung "
			+ "heben: satt, ausgeruht, Haus, Partner, Kinder, sicheres Feuer, Prediger; drücken: Hunger, Müdigkeit, "
			+ "Tote, der Wahn des Helden.", Color(1, 1, 1, 0.5), 18))
	return col


## Eine Zeile: Name | Arbeit | Zustand | Stimmung (Farbe nach Stimmung). Die ganze Zeile ist ein Knopf.
func _person_row(r: Node3D) -> Control:
	var is_open: bool = _detail == r.res_name
	var b := UiStyle.button("", Color(1, 1, 1) if is_open else Color(0.55, 0.55, 0.6), 20, Vector2(0, 58))
	b.pressed.connect(func(): _detail = "" if is_open else r.res_name; _rebuild())
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 18
	row.offset_right = -18
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var mc: Color = ResidentData.mood_color(r.mood)
	_cell(row, r.res_name + (" (Kind)" if r.is_child() else ""), 1.1, Color(1, 0.95, 0.85))
	var work: String = ("jetzt: " + r.activity) if (r.state == 9 or r.state == 13) and r.activity != "" 			else ("–" if r.is_child() else _job_text(r))
	_cell(row, work, 1.4, Color(1, 1, 1, 0.75))
	_cell(row, _state_text(r), 1.2, Color(1, 0.6, 0.5) if r.satiety < 25.0 or r.refuses() else Color(1, 1, 1, 0.75))
	var m := _cell(row, "%s %d" % [ResidentData.mood_word(r.mood), roundi(r.mood)], 0.8, mc)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	var parts := ["satt" if r.satiety >= 60.0 else ("hungrig" if r.satiety >= 25.0 else "hungert!")]
	if r.grief > 0.0:
		parts.append("trauert")
	elif r.refuses():
		parts.append("hat Angst")
	elif r.sleep_text() != "":
		parts.append(r.sleep_text())
	elif r.on_break:
		parts.append("Pause")
	else:
		parts.append("%d %%" % roundi(r.energy))
	return " · ".join(parts)


## Einzelheiten unter der Zeile (aufgeklappt).
func _person_detail(r: Node3D) -> Control:
	var lines := []
	var traits := []
	for t in r.traits:
		traits.append("%s (%s)" % [ResidentData.trait_name(t), ResidentData.trait_desc(t)])
	if not traits.is_empty():
		lines.append(", ".join(traits))
	var more := ["Energie %d %%" % roundi(r.energy)]
	if r.shift_text() != "":
		more.append(r.shift_text())   # 52. Chat: Frühaufsteher, Langschläfer, Nachtschicht
	if r.house:
		more.append("Haus (Vorrat %d)" % int(r.pantry))
	elif not r.is_child():
		more.append("kein Haus (Wohnwabe bauen oder ausbauen)")
	if not r.meals.is_empty():
		more.append("Abwechslung %d/%d%s" % [r.diet_sorts(), Config.diet_meals,
				(" (+%d Energie je Mahlzeit)" % roundi(r.diet_bonus() * Config.diet_energy)) if r.diet_bonus() > 0 else ""])
	if r.pride >= 0.5:
		more.append("stolz (+%d)" % roundi(r.pride))   # 24. Chat: besser geworden / etwas geschafft
	if r.bond_name != "":
		more.append("%s mit %s" % [r.bond_kind, r.bond_name])
	lines.append(" · ".join(more))
	var gear := []
	if r.is_patrol():
		var miss: String = r.patrol_missing()
		gear.append("Patrouille: " + ("Speer und Bogen" if miss == "" else "es fehlt " + miss))
	if not r.wgear.is_empty():
		gear.append("trägt: " + r.wgear_text())
	if r.has_dagger:
		gear.append("Steindolch")
	elif r.dagger_wood + r.dagger_stone > 0:
		gear.append("Dolch: %s da" % ("Holz" if r.dagger_wood > 0 else "Stein"))
	var sk: String = r.skills_text()
	if sk != "":
		gear.append("kann: " + sk)
	if not gear.is_empty():
		lines.append(" · ".join(gear))
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.15)))
	var l := _small("\n".join(lines), Color(1, 1, 1, 0.8))
	pc.add_child(l)
	return pc


func _small(text: String, c: Color, size := 19) -> Label:
	var l := UiStyle.label(text, size, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _job_text(r: Node3D) -> String:
	if r.job:
		var role: String = r.job.role_name(r)   # 56. Chat: Rolle am Gebäude
		return r.job.display_name() + (" · " + role if role != "" else "")
	if r.auto_job:
		return "hilft: " + {"wood": "Holz", "food": "Nahrung", "stone": "Stein"}.get(r.zone_kind, "")
	return "frei"


## Werkzeuge: schneller abbauen (Hüter und Bewohner). Stellt die Werkstatt her – höchstens bis zu ihrer Stufe.
func _tools() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	col.add_child(_section("Werkzeuge (aus der Werkstatt)"))
	for kind in ["wood", "stone", "food"]:
		var lvl: int = fortress.tools[kind]
		var name: String = fortress.TOOL_NAMES[kind]
		var verb: String = fortress.TOOL_VERBS[kind]
		var now := "%s Stufe %d" % [name, lvl] if lvl > 0 else "%s: keine" % name
		var text: String
		var block: String = fortress.tool_blocker(kind)
		if lvl >= 3:
			text = "%s – %s %d %% schneller (höchste Stufe)" % [now, verb, roundi((1.0 / fortress.tool_factor(kind) - 1.0) * 100)]
		else:
			var faster := roundi(Config.tool_speed_per_level * (lvl + 1) * 100)
			text = "%s → Stufe %d: %s %d %% schneller\n%d Holz, %d Stein%s" % [now, lvl + 1, verb, faster,
					Config.tool_cost_wood[lvl], Config.tool_cost_stone[lvl], "" if block == "" else "  (" + block + ")"]
		var b := UiStyle.button(text, Color(0.85, 0.75, 0.5), 20, Vector2(0, 84))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = block != ""
		b.pressed.connect(func(): fortress.upgrade_tool(kind); _rebuild())
		col.add_child(b)
	return col
