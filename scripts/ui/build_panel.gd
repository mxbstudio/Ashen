## Baumenü (Etappe 4 der Mauer). Knopf „Bauen“ oben links (Taste N).
## 1. Liste: Gebäude neu bauen, laufende Baustellen (aufgeben). Am PC scrollt das Mausrad weich (39. Chat).
## 2. Setzen: Das Raster im Lager wird sichtbar, die Vorschau (grün = passt, rot = kein Platz) lässt sich
##    mit dem Finger verschieben (ziehen oder auf eine Stelle tippen), dann „Hier bauen“.
##    Am PC: Pfeile/WASD verschieben um ein Feld, Enter baut, Esc geht zurück.
## Das Spiel ist pausiert, solange das Menü offen ist. Bezahlt wird nicht sofort:
## Freie Bewohner holen das Material vom Lagerplatz und bauen.
extends Control

const Building := preload("res://scripts/fortress/building.gd")

@export var player: Node3D
@export var fortress: Node3D
@export var touch_controls: Control
@export var camera_rig: Node3D

var _open_button: Button
var _menu: Control
var _box: VBoxContainer
var _scroll: ScrollContainer
var _scroll_goal := -1.0           # Mausrad: Ziel, zu dem die Liste weich gleitet (-1 = keins)
# --- Setzen ---
var _placing := ""                 # Gebäudeart, die gerade gesetzt wird ("" = Liste)
var _place_ui: Control
var _info: Label
var _ok_btn: Button
var _back_btn: Button
var _helpers: Node3D               # Raster, Sperrflächen, Vorschau (nur beim Setzen)
var _ghost: Node3D
var _ghost_mat := StandardMaterial3D.new()
var _plate_mat := StandardMaterial3D.new()
var _pos := Vector3.ZERO           # Mitte der Vorschau (auf dem Raster)
var _free_pos := Vector3.ZERO      # ungerundete Position beim Ziehen
var _touch_index := -1
var _touch_start := Vector2.ZERO
var _touch_last := Vector2.INF     # letzte Fingerstelle beim Ziehen
var _moved := false
var _plot_mat := StandardMaterial3D.new()
var _grid_mat := StandardMaterial3D.new()   # Umriss der Waben bzw. Rasterlinien
var _busy_mat := StandardMaterial3D.new()   # besetzt / gesperrt
var _hex_view: MeshInstance3D               # 55. Chat: die kleinen Waben rund um den Bauplatz
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	# --- Liste ---
	_menu = Control.new()
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.add_to_group("touch_blockers")
	add_child(_menu)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(bg)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiStyle.keep_in_column(scroll, 24)
	scroll.offset_top = 60
	scroll.offset_bottom = -150
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.gui_input.connect(_scroll_wheel)
	_menu.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_box)
	var done := UiStyle.button("Done", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
	done.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	UiStyle.keep_in_column(done, 24)
	done.offset_top = -130
	done.offset_bottom = -30
	done.pressed.connect(close)
	_menu.add_child(done)
	# --- Setzen: oben ein Hinweis, unten zwei Knöpfe; dazwischen sieht man das Lager ---
	_place_ui = Control.new()
	_place_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_place_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_ui.visible = false
	add_child(_place_ui)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0.75), Color(1, 0.8, 0.5, 0.5)))
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	UiStyle.keep_in_column(top, 16)
	top.offset_top = 330
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_to_group("touch_blockers")
	_place_ui.add_child(top)
	_info = UiStyle.label("", 24)
	top.add_child(_info)
	_ok_btn = UiStyle.button("Build here" + UiStyle.key_hint("Enter"), Color(0.4, 0.95, 0.45), 30, Vector2(0, 100))
	_ok_btn.pressed.connect(_confirm)
	_back_btn = UiStyle.button("Back" + UiStyle.key_hint("Esc"), Color(0.9, 0.6, 0.45), 30, Vector2(0, 100))
	_back_btn.pressed.connect(_back_to_list)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	UiStyle.keep_in_column(row, 24)
	row.offset_top = -150
	row.offset_bottom = -40
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in [_back_btn, _ok_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_to_group("touch_blockers")
		row.add_child(b)
	_place_ui.add_child(row)
	# Knopf zum Öffnen (oben links neben „Lager“)
	_open_button = UiStyle.button("Build" + UiStyle.key_hint("N"), Color(0.95, 0.7, 0.35), 18, Vector2(130, 54))
	_open_button.add_to_group("touch_blockers")
	_open_button.pressed.connect(open)
	_open_button.visible = false
	add_sibling.call_deferred(_open_button)
	for m in [_ghost_mat, _plate_mat, _plot_mat, _grid_mat, _busy_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = m == _plate_mat
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grid_mat.albedo_color = Color(1, 0.95, 0.8, 0.22)
	_busy_mat.albedo_color = Color(1, 0.3, 0.25, 0.16)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(delta: float) -> void:
	var show: bool = player.is_alive() and not visible and not get_tree().paused
	if _open_button.visible != show:
		_open_button.visible = show
	UiStyle.place_in_row(_open_button, 3)
	if _scroll_goal >= 0.0:
		var v := lerpf(float(_scroll.scroll_vertical), _scroll_goal, 1.0 - exp(-14.0 * delta))
		if absf(v - _scroll_goal) < 1.0:
			v = _scroll_goal
			_scroll_goal = -1.0
		_scroll.scroll_vertical = roundi(v)
	if _placing != "" and camera_rig:
		# Kamera folgt der Vorschau (das Spiel ist pausiert, die Kamera bewegt sich sonst nicht)
		var w := 1.0 - exp(-8.0 * delta)
		camera_rig.global_position = camera_rig.global_position.lerp(_pos, w)


## 39. Chat (Max: am PC scrollt das Menü in groben Stufen): das Mausrad schiebt ein Ziel, die Liste gleitet hin.
func _scroll_wheel(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var dir := 0.0
	if event.button_index == MOUSE_BUTTON_WHEEL_UP:
		dir = -1.0
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		dir = 1.0
	if dir == 0.0:
		return
	var bar := _scroll.get_v_scroll_bar()
	var base := _scroll_goal if _scroll_goal >= 0.0 else float(_scroll.scroll_vertical)
	_scroll_goal = clampf(base + dir * 110.0 * maxf(event.factor, 0.2), 0.0, maxf(bar.max_value - bar.page, 0.0))
	_scroll.accept_event()


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	_show_list()


func close() -> void:
	_end_placing()
	visible = false
	get_tree().paused = false


# --- Liste ------------------------------------------------------------------------

func _show_list() -> void:
	_end_placing()
	_menu.visible = true
	_rebuild()


func _rebuild() -> void:
	for c in _box.get_children():
		c.queue_free()
	_box.add_child(UiStyle.label("Build", 40, Color(1, 0.85, 0.5)))
	_box.add_child(UiStyle.label("Pick a building and place it on the grid in the camp. The materials must be in storage: "
			+ "free residents fetch them from the stockpile and build (only during work hours).",
			20, Color(1, 1, 1, 0.6)))
	_box.add_child(UiStyle.label("In storage: %d wood (%d for the fire) · %d stone" % [int(fortress.wood),
			mini(int(fortress.wood), Config.fire_wood_reserve), int(fortress.stone)], 22, Color(1, 0.9, 0.6)))
	# Fünfzehnter Chat: keine Ausbaustufen mehr – Gruppen, darin erst das Baubare, dann grau „braucht: …“
	var cols := [Color(0.95, 0.7, 0.35), Color(0.6, 0.85, 0.5), Color(0.95, 0.6, 0.45), Color(0.85, 0.85, 0.4),
			Color(0.65, 0.75, 0.95), Color(0.85, 0.65, 0.9)]
	for gi in fortress.BUILD_GROUPS.size():
		var group: Array = fortress.BUILD_GROUPS[gi]
		_box.add_child(_section(group[0]))
		var locked := []
		for kind in group[1]:
			if not fortress.kind_unlocked(kind):
				locked.append(kind)
				continue
			if kind == "outpost" and fortress.outposts() >= Config.outposts_max:
				_box.add_child(_note("Small Watchtowers: all %d built or under construction" % Config.outposts_max))
				continue
			var c := _cost_of(kind)
			var miss: String = fortress.missing_text(c, true)   # 18.12. (Max): erst bauen, wenn das Material da ist
			if miss != "":
				_box.add_child(_entry(Building.NAMES[kind], "%s – %s · %s" % [Building.cost_text(c), miss, _desc(kind)],
						Color(0.42, 0.42, 0.42), func(): pass, _counts(kind), true))
				continue
			_box.add_child(_entry(Building.NAMES[kind], "%s – %s" % [Building.cost_text(c), _desc(kind)],
					cols[gi % cols.size()], _start_placing.bind(kind), _counts(kind)))
		for kind in locked:
			_box.add_child(_entry(Building.NAMES[kind], "%s · %s" % [fortress.kind_needs_text(kind), _desc(kind)],
					Color(0.42, 0.42, 0.42), func(): pass, Vector2i(-1, 0), true))
	_lantern_rows()
	var list: Array = fortress.sites()
	if not list.is_empty():
		_box.add_child(_section("Construction sites"))
		for s in list:
			_box.add_child(_site_row(s))
	UiStyle.pass_touch(_box)


## Laternen (elfter Chat): eine Fackel zur Laterne ausbauen lassen – die Schmiede macht sie, ein Bewohner setzt sie ein.
func _lantern_rows() -> void:
	var torches: Array = get_tree().get_nodes_in_group("torches").filter(func(t): return t.built)
	if torches.is_empty() or not fortress.has_built("smithy"):
		return
	_box.add_child(_section("Upgrade torches to lanterns"))
	_box.add_child(_note("The smithy makes a lantern from %d iron and %d planks, and a resident installs it. It burns charcoal – 1 charcoal lasts %d× as long as 1 wood –, shines a little farther, and Lighteaters need twice as long.%s" % [
			Config.lantern_iron, Config.lantern_boards, int(Config.lantern_burn_factor),
			"" if fortress.has_built("smithy") else " (No smithy yet!)"]))
	for t in torches:
		if t.lantern:
			_box.add_child(_note("%s: done" % t.title()))
		elif t.lantern_wanted:
			_box.add_child(_note("%s: lantern ordered%s" % [t.title(), " – in storage, being delivered" if fortress.amount("laterne") >= 1.0 else ""]))
		else:
			var btn := UiStyle.button("%s → lantern (%d iron, %d planks)" % [t.title(), Config.lantern_iron, Config.lantern_boards],
					Color(0.95, 0.8, 0.45), 21, Vector2(0, 70))
			btn.pressed.connect(func():
				t.lantern_wanted = true
				_rebuild())
			_box.add_child(btn)


## Knopf im Baumenü (Wunsch Max, zwölfter Chat): Name hell, darunter Kosten und Beschreibung kleiner und
## gedämpfter, alles linksbündig. Rechts ein Zähler, wie oft es das Gebäude schon gibt (counts = [gebaut, im Bau]).
func _entry(title: String, text: String, col: Color, on_press: Callable, counts := Vector2i(-1, 0), grey := false) -> Control:
	var wrap := MarginContainer.new()      # Knopf und Beschriftung liegen übereinander, gleich groß
	var btn := UiStyle.button("", col, 18, Vector2(0, 84))
	btn.pressed.connect(on_press)
	wrap.add_child(btn)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 9)
	wrap.add_child(pad)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	pad.add_child(row)
	var col_box := VBoxContainer.new()
	col_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col_box.add_theme_constant_override("separation", 2)
	row.add_child(col_box)
	var t := UiStyle.label(title, 23, Color(1, 1, 1, 0.45) if grey else Color(1, 0.97, 0.88))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col_box.add_child(t)
	var d := UiStyle.label(text, 17, Color(1, 0.8, 0.6, 0.6) if grey else Color(1, 1, 1, 0.62))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col_box.add_child(d)
	if counts.x >= 0:
		var n := VBoxContainer.new()
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.alignment = BoxContainer.ALIGNMENT_CENTER
		n.custom_minimum_size.x = 64
		var big := UiStyle.label("%d×" % counts.x, 30, Color(1, 0.95, 0.75) if counts.x > 0 else Color(1, 1, 1, 0.3))
		n.add_child(big)
		var small := UiStyle.label("built" if counts.y == 0 else "+%d under construction" % counts.y, 14,
				Color(1, 1, 1, 0.5) if counts.y == 0 else Color(1, 0.8, 0.45, 0.9))
		n.add_child(small)
		row.add_child(n)
	return wrap


## Wie oft gibt es das schon? (Wunsch Max, elfter Chat) – [gebaut, im Bau].
func _counts(kind: String) -> Vector2i:
	var c := Vector2i.ZERO
	for b in fortress.buildings:
		if b.kind == kind:
			if b.built:
				c.x += 1
			else:
				c.y += 1
	return c


func _cost_of(kind: String) -> Dictionary:
	return Building.kind_cost(kind)


func _desc(kind: String) -> String:
	match kind:
		"kitchen": return "1 job: cooks grain into porridge (raw grain isn't edible). With a farm nearby, upgrades to a Tavern"
		"farm": return "Farmstead in a whole hex, fields around it as wedges: level 1 = 2, each level 2 more (up to 6). Farmers sow and reap – %d grain per bed, straight from the farm to storage" % Config.field_yield
		"house": return "Housing hex: a well and 2 houses for %d residents each – each level one more house (up to 6), from level %d timber-framed (mood +%d). Needs a whole hex" % [
				Config.hut_places, Config.house_fine_level, int(Config.timber_mood)]
		"stall": return "Once built, you choose the animals: chickens (%d places, eggs), pigs (%d, meat, hides), sheep (%d, cloth) or cattle (%d, milk, meat, hides)" % [
				Config.stall_hens, Config.stall_pigs, Config.stall_sheep, Config.stall_cattle]
		"bakery": return "With a hand mill: %s (needs firewood). Upgrade with a mill (needs Carpentry): grain → flour → more bread, faster" % Building.recipe_text(kind)
		"brewery": return "%s – an ale with dinner lifts the mood (+%d)" % [Building.recipe_text(kind), int(Config.beer_mood)]
		"sawmill": return "%s – planks for the mine, smithy and timber houses" % Building.recipe_text(kind)
		"charcoal": return "Charcoal kiln: %s – for the Bloomery and the Smithy" % Building.recipe_text(kind)
		"mine": return "Only right at the wall: 1 iron ore every %d s from the rock below" % int(Config.mine_seconds)
		"smelter": return "%s – then the Workshop can be upgraded to a Smithy" % Building.recipe_text(kind)
		"smithy": return "%s – finally a supply of tools" % Building.recipe_text(kind)
		"workshop": return "Bows and arrows from wood. Upgrade to Smithy (needs Bloomery, + %d stone, %d planks): tools, spears, lanterns, gear" % [
				Config.cost_smithy_stone, Config.cost_smithy_boards]
		"quarry": return "Only right at the wall: stone"
		"tannery": return "%s – hides from the stalls become leather: for clothing (mood) and the smithy" % Building.recipe_text(kind)
		"church": return "Great monastery: mood +%d for everyone, grief fades faster. Keeps the relics the hero finds outside" % int(Config.church_mood)
		"herbgarden": return "1 herbwife: healing herbs for the healers. Can later be converted into an Orchard"
		"ashcatcher": return "1 ash gatherer: catches falling ash – fertilizes fields or remains as a legacy for the next run"
		"altar": return "Small shrine: the hero kneels here once a day – madness −%d (−%d / −%d when upgraded). From level 3 residents pray here too" % [
				int(Config.altar_madness[0]), int(Config.altar_madness[1]), int(Config.altar_madness[2])]
		"cemetery": return "The graves move here (%d places). Grief fades faster, mourners visit the grave. 1 gravedigger buries the dead (funeral) and tends the graves" % Config.cemetery_graves
		"infirmary": return "Healers (2 places): train here, go out with the patrol and heal residents, guards and patrols"
		"school": return "Here you buy new range shapes for your attacks (Star, Outer Ring …) and strengthen shapes – with iron, planks, stone"
		"guardhouse": return "Patrols (2 places): out beyond the wall with spear and bow from storage, protecting the gatherers"
		"woodcutter": return "2 woodcutters: fell trees up to %d m around the hut – best by the grove" % int(Config.hut_radius)
		"gatherer": return "2 gatherers: collect mushrooms up to %d m around the hut – best by the grove" % int(Config.hut_radius)
		"storehouse": return "+%d space for wood, food and stone" % Config.storehouse_bonus
		"workshop": return "1 job: bows (needs wood)"
		"outpost": return "Outside beyond the wall (spaced apart): up to %d tower guards shoot from above during work hours, the torch keeps Crawlers away. Materials are carried out" % Config.outpost_guards
		"fisherhut": return "Out by the brook (east edge): %d fishers catch fish by day – but unprotected. Patrols nearby act as escort" % Config.fisherhut_places
	return ""


func _site_row(s: Node3D) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var c: Dictionary = s.build_cost()
	var t: String = s.display_name()
	if s.materials_complete():
		t += "\nunder construction – %d %%" % roundi(s.site_fraction() * 100.0)
	else:
		var parts := []
		for g in c:
			parts.append("%s %d/%d" % [Goods.name_of(g), int(s.input.get(g, 0.0)), c[g]])
		t += "\nMaterials: " + " · ".join(parts)
	var l := UiStyle.label(t, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var x := UiStyle.button("Abandon", Color(1, 0.5, 0.4), 20, Vector2(140, 70))
	x.pressed.connect(func():
		fortress.cancel_site(s)
		_rebuild())
	row.add_child(x)
	return row


func _section(t: String) -> Label:
	var h := UiStyle.label(t, 28, Color(1, 0.75, 0.4))
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return h


func _note(t: String) -> Label:
	var l := UiStyle.label(t, 22, Color(1, 1, 1, 0.55))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


# --- Setzen -----------------------------------------------------------------------

func _start_placing(kind: String) -> void:
	_placing = kind
	fortress.placing = kind
	fortress.paths.set_highlight(true, fortress.district_of(kind))
	fortress.paths_out.set_highlight(true)
	_menu.visible = false
	_place_ui.visible = true
	_make_helpers()
	touch_controls.visible = false   # Joystick und Knöpfe stören beim Setzen
	var p: Vector3 = player.global_position + player.facing * 4.0
	if kind == "mine" or kind == "quarry":
		p.z = fortress.BUILD_MIN.y + 2.0   # Mine und Steinbruch gehören an die Mauer
	elif Building.is_outwork(kind):
		p = Vector3(43, 0, -24) if player.global_position.z > -17.0 or player.global_position.x < 30.0 else ZoneDefs.stream_nearest(player.global_position) - Vector3(2.8, 0, 0)
	elif kind == "outpost" and player.global_position.z > -17.0:
		p = Vector3(10, 0, -24)             # draußen vor der Mauer
	_free_pos = _find_free_near(p)
	_set_pos(_free_pos)
	if camera_rig:
		camera_rig.global_position = player.global_position


func _end_placing() -> void:
	_placing = ""
	fortress.placing = ""
	_touch_index = -1
	fortress.paths.set_highlight(false)
	fortress.paths_out.set_highlight(false)
	if touch_controls:
		touch_controls.visible = true
	if _place_ui:
		_place_ui.visible = false
	if _helpers and is_instance_valid(_helpers):
		_helpers.queue_free()
	_helpers = null
	_hex_view = null


func _back_to_list() -> void:
	_show_list()


func _confirm() -> void:
	if _placing == "" or fortress.place_blocker(_pos, _placing) != "":
		return
	var b: Node3D = fortress.add_site(_placing, _pos)
	Sfx.play("pickup", -4.0)
	get_tree().call_group("hud", "toast", "Site %s placed – builders are fetching %s" % [b.display_name(),
			Building.cost_text(b.build_cost())])
	close()


## Nächste freie Stelle um p (höchstens 40 m weit): im Dorf die nächste passende Wabe, draußen spiralförmig auf
## dem Raster.
func _find_free_near(p: Vector3) -> Vector3:
	var r := 40.0 if _in_village() else 24.0   # draußen prüft jede Wabe auch Bäume und Felsen (teurer)
	var mn: Vector2 = fortress.area_min(_placing)
	var list: Array = Hex.centers_in(p.x - r, maxf(p.z - r, Hex.WALL_IN if _in_village() else mn.y), p.x + r, p.z + r)
	list.sort_custom(func(a, b): return a.distance_to(p) < b.distance_to(p))
	for c in list:
		if fortress.place_blocker(c, _placing) == "":
			return c
	return _snap(_clamp_area(p))


## Wird im Dorf gebaut (sonst draußen vor der Mauer)?
func _in_village() -> bool:
	return not Building.is_outside_kind(_placing)


func _clamp_area(p: Vector3) -> Vector3:
	var h := Vector2.ONE * Building.SIZE / 2.0
	var mn: Vector2 = fortress.area_min(_placing)
	var mx: Vector2 = fortress.area_max(_placing)
	if _in_village():
		h = Vector2.ZERO
		mn.y = Hex.WALL_IN + 0.2
	return Vector3(clampf(p.x, mn.x + h.x, mx.x - h.x), 0, clampf(p.z, mn.y + h.y, mx.y - h.y))


func _snap(p: Vector3) -> Vector3:
	return fortress.place_pos(_placing, p)


func _set_pos(p: Vector3) -> void:
	_free_pos = _clamp_area(p)
	_pos = _snap(_free_pos)
	if _ghost:
		_ghost.position = _pos + Vector3(0, 0.02, 0)
	var why: String = fortress.place_blocker(_pos, _placing)
	var ok := why == ""
	var col := Color(0.35, 1.0, 0.45) if ok else Color(1.0, 0.35, 0.3)
	_ghost_mat.albedo_color = Color(col, 0.45)
	_plate_mat.albedo_color = Color(col, 0.3)
	_ok_btn.disabled = not ok
	if _hex_view:
		_draw_hexes()
	var title: String = Building.NAMES[_placing]
	_info.text = "%s – %s\n%s" % [title, Building.cost_text(_cost_of(_placing)),
			("There's room here. Drag or tap a hex to move." if _in_village()
			else "There's room here. Drag or tap to move.") if ok else "Not here: %s" % why]
	# Nachbarn (Wunsch Max): wer würde hier direkt beliefern bzw. beliefert werden?
	var near: String = fortress.near_partners_text(_placing, [_pos.x - 2.0, _pos.z - 2.0, _pos.x + 2.0, _pos.z + 2.0])
	if near != "":
		_info.text += "\nDelivered directly (no stockpile): " + near
	# 60. Chat (Max): Viertel nur als Hinweis – bauen darf man überall
	var d: Array = fortress.district_of(_placing)
	if ok and not d.is_empty() and _in_village() and not (_pos.x >= d[1][0] and _pos.x <= d[1][2] and _pos.z >= d[1][1] and _pos.z <= d[1][3]):
		_info.text += "\nTip: fits better in the %s quarter (%s, highlighted)." % [d[0], d[2]]


## Die Waben rund um den Bauplatz (_draw_hexes) und die Vorschau (das Haus bzw. die Felder der Farm).
func _make_helpers() -> void:
	_helpers = Node3D.new()
	fortress.add_child(_helpers)
	_hex_view = MeshInstance3D.new()
	_hex_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_helpers.add_child(_hex_view)
	_ghost = Node3D.new()
	_helpers.add_child(_ghost)
	if _placing == "farm":
		_plot_mat.albedo_color = Color(0.95, 0.8, 0.35, 0.35)
		for s in Building.PLOT_ORDER.slice(0, 2):
			var g := MeshInstance3D.new()
			g.mesh = Building.wedge_mesh(s)
			g.material_override = _plot_mat
			g.position.y = 0.035
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ghost.add_child(g)
	var house := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(1.8, 3.4, 1.8) if _placing == "outpost" \
			else Vector3(4.4, 5.0, 7.4) if _placing == "church" else Vector3(1.4, 1.6, 1.4) if _placing == "house" \
			else Vector3(3.4, 2.0, 3.0)
	house.mesh = hb
	house.material_override = _ghost_mat
	house.position.y = hb.size.y / 2.0
	house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(house)


## 55. Chat: die kleinen Waben im Umkreis von 14 m um den Bauplatz – Umriss hell, besetzt oder gesperrt rot, der Platz
## des neuen Gebäudes grün (bzw. rot, wenn es dort nicht geht). Draußen gilt als besetzt, was andere Gebäude belegen.
func _draw_hexes() -> void:
	var z0 := Hex.WALL_IN if _in_village() else _pos.z - 14.0
	var near: Array = Hex.centers_in(_pos.x - 14.0, maxf(z0, _pos.z - 14.0), _pos.x + 14.0,
			_pos.z + 14.0 if _in_village() else minf(_pos.z + 14.0, Hex.WALL_OUT)).filter(
			func(c): return c.distance_to(_pos) < 14.0)
	var mine := {}
	for c in Building.plot_hexes(_placing, _pos):
		mine[Hex.key(c)] = c
	var lines := PackedVector3Array()
	var busy := PackedVector3Array()
	var plot := PackedVector3Array()
	for c in near:
		var cs: Array = Hex.corners(c)
		for i in 6:
			var a: Vector2 = cs[i]
			var b: Vector2 = cs[(i + 1) % 6]
			if (a.y >= Hex.WALL_IN and b.y >= Hex.WALL_IN) or (a.y <= Hex.WALL_OUT and b.y <= Hex.WALL_OUT):
				lines.append_array([Vector3(a.x, 0.05, a.y), Vector3(b.x, 0.05, b.y)])
		if mine.has(Hex.key(c)):
			_hex_fill(plot, c)
		elif _hex_busy(c):
			_hex_fill(busy, c)
	var im := ImmediateMesh.new()
	for part in [[lines, _grid_mat, Mesh.PRIMITIVE_LINES], [busy, _busy_mat, Mesh.PRIMITIVE_TRIANGLES],
			[plot, _plate_mat, Mesh.PRIMITIVE_TRIANGLES]]:
		if part[0].is_empty():
			continue
		im.surface_begin(part[2], part[1])
		for v in part[0]:
			im.surface_add_vertex(v)
		im.surface_end()
	_hex_view.mesh = im


func _hex_busy(c: Vector3) -> bool:
	if _in_village():
		return fortress.hex_owner(c) != null or fortress.core_reason(c) != "" or not fortress.is_free_ground(c, 0.0)
	for b in fortress.buildings:
		if Building.is_outside_kind(b.kind):
			var a: Array = b.rect()
			if c.x > a[0] and c.x < a[2] and c.z > a[1] and c.z < a[3]:
				return true
	return false


static func _hex_fill(out: PackedVector3Array, c: Vector3) -> void:
	var cs: Array = Hex.corners(c, Hex.radius() - 0.08)
	for i in 6:
		var a: Vector2 = cs[i]
		var b: Vector2 = cs[(i + 1) % 6]
		out.append_array([Vector3(c.x, 0.03, c.z), Vector3(b.x, 0.03, b.y), Vector3(a.x, 0.03, a.y)])


## Stelle auf dem Boden unter einem Bildschirmpunkt.
func _ground(screen: Vector2) -> Vector3:
	var cam: Camera3D = camera_rig.camera
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if absf(d.y) < 0.001:
		return o
	return o + d * (-o.y / d.y)


func _over_button(pos: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group("touch_blockers"):
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _placing == "":
		if event.is_action_pressed("ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1 and not _over_button(event.position):
			_touch_index = event.index
			_touch_start = event.position
			_touch_last = Vector2.INF
			_moved = false
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			if not _moved:
				_set_pos(_ground(event.position))   # angetippt: dorthin
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		if event.position.distance_to(_touch_start) > 14.0:
			_moved = true
			_touch_last = _touch_start if _touch_last == Vector2.INF else _touch_last
		if _moved:
			# um so viel verschieben, wie der Finger über den Boden gewandert ist
			var d := _ground(event.position) - _ground(_touch_last)
			_set_pos(_free_pos + Vector3(d.x, 0, d.z))
			_touch_last = event.position
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_confirm()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_back_to_list()
		get_viewport().set_input_as_handled()
	else:
		var dir := Vector2.ZERO
		if event.is_action_pressed("move_left"):
			dir = Vector2.LEFT
		elif event.is_action_pressed("move_right"):
			dir = Vector2.RIGHT
		elif event.is_action_pressed("move_up"):
			dir = Vector2.UP
		elif event.is_action_pressed("move_down"):
			dir = Vector2.DOWN
		if dir != Vector2.ZERO:
			# die Kamera schaut schräg (45°) aufs Raster: rechts/links = x, hoch/runter = z (im Dorf: eine Wabe weiter)
			var step := Vector3(dir.x * 1.5 * Hex.radius(), 0, dir.y * Hex.height())
			_set_pos(_pos + step)
			get_viewport().set_input_as_handled()
