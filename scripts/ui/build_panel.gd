## Baumenü (Etappe 4 der Mauer). Knopf „Bauen“ oben links (Taste N).
## 1. Liste: Gebäude neu bauen, laufende Baustellen (aufgeben). Am PC scrollt das Mausrad weich (39. Chat).
## 2. Setzen: Das Raster im Lager wird sichtbar, die Vorschau (grün = passt, rot = kein Platz) lässt sich
##    mit dem Finger verschieben (ziehen oder auf eine Stelle tippen), dann „Hier bauen“.
##    Am PC: Pfeile/WASD verschieben um ein Feld, Enter baut, Esc geht zurück.
## Das Spiel ist pausiert, solange das Menü offen ist. Bezahlt wird nicht sofort:
## Freie Bewohner holen das Material vom Lagerplatz und bauen.
extends Control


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
var _about: Label                  # was das Gebäude bringt, ungekürzt
var _ok_btn: Button
var _turn_btn: Button
var _back_btn: Button
var _helpers: Node3D               # Raster, Sperrflächen, Vorschau (nur beim Setzen)
var _ghost: MeshInstance3D
var _ghost_door: MeshInstance3D
var _ghost_wings: Array = []
var _faces := false                # Tür nach +x
var _turned := false               # … auf Wunsch gedreht
var _ghost_mat := StandardMaterial3D.new()
var _plate_mat := StandardMaterial3D.new()
var _door_mat := StandardMaterial3D.new()
var _pos := Vector3.ZERO           # Mitte der Vorschau (auf dem Raster)
var _free_pos := Vector3.ZERO      # ungerundete Position beim Ziehen
var _touch_index := -1
var _touch_start := Vector2.ZERO
var _touch_last := Vector2.INF     # letzte Fingerstelle beim Ziehen
var _moved := false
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
	UiStyle.backdrop(_menu)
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
	UiStyle.foot(_menu, close)
	# --- Setzen: oben ein Hinweis, unten zwei Knöpfe; dazwischen sieht man das Lager ---
	_place_ui = Control.new()
	_place_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_place_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place_ui.visible = false
	add_child(_place_ui)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UiStyle.panel())
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	UiStyle.keep_in_column(top, 16)
	top.offset_top = 330
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_to_group("touch_blockers")
	_place_ui.add_child(top)
	var texts := VBoxContainer.new()
	top.add_child(texts)
	_info = UiStyle.label("", 24)
	_about = UiStyle.label("", 18, Color(UiStyle.BONE, 0.65))
	texts.add_child(_info)
	texts.add_child(_about)
	_ok_btn = UiStyle.button("Build here" + UiStyle.key_hint("Enter"), UiStyle.EMBER, 26, Vector2.ZERO, true)
	_ok_btn.pressed.connect(_confirm)
	_back_btn = UiStyle.close_button(_back_to_list, "Back" + UiStyle.key_hint("Esc"))
	var row := UiStyle.foot(_place_ui)
	_turn_btn = UiStyle.button("Turn" + UiStyle.key_hint("R"), Color(0.8, 0.8, 0.85), 26, Vector2(130, 0))
	_turn_btn.pressed.connect(_turn)
	_ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for b in [_turn_btn, _ok_btn, _back_btn]:
		b.add_to_group("touch_blockers")
		row.add_child(b)
	# Knopf zum Öffnen (oben links neben „Lager“)
	_open_button = UiStyle.icon_button("build", "Build" + UiStyle.key_hint("N"))
	_open_button.pressed.connect(open)
	_open_button.visible = false
	add_sibling.call_deferred(_open_button)
	for m in [_ghost_mat, _door_mat, _plate_mat, _grid_mat, _busy_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = m == _plate_mat
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_grid_mat.albedo_color = Color(1, 0.95, 0.8, 0.22)
	_door_mat.albedo_color = Color(0.05, 0.04, 0.03, 0.9)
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


## Fertiges Gebäude versetzen (Knopf „Move“ im Gebäude-Menü): dieselbe Vorschau wie beim Setzen, startet am alten Platz.
func move(b: Building) -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	fortress.construction.set_moving(b)
	_start_placing(b.kind)


## Einen Flügel an den Betrieb b setzen (Gebäude-Menü, Improve): dieselbe Vorschau, sie startet am nächsten freien Platz.
func grow(b: Building) -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	fortress.construction.growing = b
	_start_placing(b.kind)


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
	_box.add_child(UiStyle.label("Build", 44, Color(1, 0.85, 0.6)))
	for group in Growth.BUILD_GROUPS:
		_box.add_child(UiStyle.section(group[0]))
		var locked: Array = group[1].filter(func(k): return not fortress.growth.kind_unlocked(k) or fortress.construction.taken(k))
		for kind in group[1].filter(func(k): return not k in locked) + locked:
			_box.add_child(_entry(kind, kind in locked))
	var list: Array = fortress.construction.sites().filter(func(s): return not s.built)
	if not list.is_empty():
		_box.add_child(UiStyle.section("Construction sites"))
		for s in list:
			_box.add_child(_site_row(s))
	UiStyle.pass_touch(_box)


## Ein Gebäude: links sein Bild, rechts Name, was es bringt und der Preis in Waren (rot = fehlt), oben rechts, wie oft es steht.
func _entry(kind: String, locked: bool) -> Control:
	var c := _cost_of(kind)
	var can: bool = not locked and fortress.missing_text(c, true) == ""   # 18.12. (Max): erst bauen, wenn das Material da ist
	var btn := UiStyle.button("", UiStyle.EMBER if can else Color(0.4, 0.4, 0.42), 18, Vector2(0, 156))
	if can:
		btn.pressed.connect(_start_placing.bind(kind))
	btn.clip_contents = true
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_right = -16
	row.offset_bottom = -2
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(row)
	row.add_child(UiStyle.picture("gebaeude/" + BuildingData.look_file(kind, 2, "", true, 1), Vector2(236, 0), 0.35, 1.15 if can else 0.42))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	var n := _counts(kind)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	var t := UiStyle.label(BuildingData.NAMES[kind], 25, Color(1, 0.9, 0.74) if can else Color(UiStyle.BONE, 0.45))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if kind == "house" and n != Vector2i.ZERO:
		var q := UiStyle.label("%d×%s" % [n.x, " +%d" % n.y if n.y else ""], 22, Color(UiStyle.BONE, 0.7))
		q.autowrap_mode = TextServer.AUTOWRAP_OFF
		head.add_child(q)
	var d := UiStyle.label(_desc(kind), 17, Color(UiStyle.BONE, 0.66 if can else 0.34))
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	d.max_lines_visible = 2
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
	v.add_child(d)
	if locked:
		var stands: bool = fortress.construction.taken(kind)
		var l := UiStyle.label("Stands already. Enlarge it in its own menu" if stands else fortress.growth.kind_needs_text(kind), 18,
				Color(0.62, 0.9, 0.62, 0.8) if stands else Color(0.86, 0.5, 0.3, 0.85))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(l)
	else:
		v.add_child(UiStyle.price(c, fortress.amount, 1.0 if can else 0.6))
	return btn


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
	return BuildingData.kind_cost(kind)


func _desc(kind: String) -> String:
	match kind:
		"kitchen": return "1 job: cooks grain into porridge (raw grain isn't edible). With a farm nearby, upgrades to a Tavern"
		"farm": return "Farmstead with grain growing all around it: %d beds, each level %d more. Farmers sow, the grain ripens for 2 days, then the whole harvest comes in at once – %d grain per bed. Yields far more than mushrooms, but needs a Cookfire" % [Building.BEDS, Building.BEDS, Config.field_yield]
		"house": return "Home for %d residents, with an upper floor for %d. Level 3 is timber-framed (mood +%d). Houses built wall to wall grow together" % [
				Config.hut_places, Config.hut_places * 2, int(Config.timber_mood)]
		"stall": return "Once built, you choose the animals: chickens (%d places, eggs), pigs (%d, meat, hides), sheep (%d, cloth) or cattle (%d, milk, meat, hides)" % [
				Config.stall_hens, Config.stall_pigs, Config.stall_sheep, Config.stall_cattle]
		"bakery": return "With a hand mill: %s (needs firewood). Upgrade with a mill (needs Carpentry): grain → flour → more bread, faster" % BuildingData.recipe_text(kind)
		"sawmill": return "%s – planks for the mine, smithy and timber houses" % BuildingData.recipe_text(kind)
		"charcoal": return "Charcoal kiln: %s – for the Bloomery (Iron Mine level 2) and the Smithy" % BuildingData.recipe_text(kind)
		"mine": return "Only right at the wall: 1 iron ore every %d s from the rock below" % int(Config.mine_seconds)
		"smithy": return "%s – finally a supply of tools" % BuildingData.recipe_text(kind)
		"workshop": return "Bows and arrows from wood. Upgrade to Smithy (needs Iron Mine level 2, + %d stone, %d planks): tools, spears, gear" % [
				Config.cost_smithy_stone, Config.cost_smithy_boards]
		"quarry": return "Only right at the wall: stone"
		"herbgarden": return "Healing herbs for the healers. Level 2 adds fruit trees: every second harvest is fruit"
		"ashcatcher": return "1 ash gatherer: catches falling ash – buys shapes for your attacks or remains as a legacy"
		"altar": return "Shrine: the hero kneels here once a day – madness −%d (−%d / −%d when upgraded). Keeps the relics found outside. From level 2: mood +%d for everyone, grief fades faster. Residents driven mad by mushrooms pray here" % [
				int(Config.altar_madness[0]), int(Config.altar_madness[1]), int(Config.altar_madness[2]), int(Config.church_mood)]
		"cemetery": return "The graves move here (%d places). Grief fades faster, mourners visit the grave. 1 gravedigger buries the dead (funeral) and tends the graves" % Config.cemetery_graves
		"infirmary": return "Healers (2 places): train here, then heal residents and guards in the village"
		"woodcutter": return "2 woodcutters: fell trees up to %d m around the hut – best by the grove" % int(Config.hut_radius)
		"gatherer": return "2 gatherers: tend %d mushroom beds at the hut from the start, each level adds %d. By the grove they pick the wild patches too. Food right away, but little – and nothing but mushrooms drives people mad" % [
				Config.mushroom_beds, Config.mushroom_beds_level]
		"storehouse": return "A second stockpile: everyone nearby brings and fetches goods here · +%d space for wood, food, stone and every other good" % Config.storehouse_bonus
		"workshop": return "1 job: bows (needs wood)"
		"fisherhut": return "By the brook (east edge): %d fishers catch fish by day. Safe in the village, or outside: unprotected, but %d %% more fish" % [
				Config.fisherhut_places, roundi((1.0 / Config.fisherhut_camp - 1.0) * 100.0)]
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
	if s.level > 0:
		return row                 # wird versetzt
	var x := UiStyle.button("Abandon", Color(1, 0.5, 0.4), 20, Vector2(140, 70))
	x.pressed.connect(func():
		fortress.construction.cancel_site(s)
		_rebuild())
	row.add_child(x)
	return row


# --- Setzen -----------------------------------------------------------------------

func _start_placing(kind: String) -> void:
	_placing = kind
	fortress.construction.placing = kind
	fortress._hover_step()   # das Schild unter der Maus weicht den Zeichen
	get_tree().call_group("hud", "queue_redraw")
	fortress.paths.set_highlight(true, Construction.district_of(kind))
	fortress.paths_out.set_highlight(true)
	_menu.visible = false
	_place_ui.visible = true
	_make_helpers()
	touch_controls.visible = false   # Joystick und Knöpfe stören beim Setzen
	var p: Vector3 = player.global_position + player.facing * 4.0
	var old: Building = fortress.construction.moving
	var works: Building = fortress.construction.growing
	var spot: Array = fortress.construction.wing_spot(works) if works else []
	fortress.construction.growing = works   # wing_spot setzt es zurück
	if old:
		p = old.position
	elif works:
		p = spot[0] if spot else works.position + Vector3(3.4, 0, 0)
	elif BuildingData.AT_WALL.has(kind):
		p.z = Construction.BUILD_MIN.y + 2.0   # Mine und Steinbruch gehören an die Mauer
	elif BuildingData.is_outwork(kind):
		p = ZoneDefs.stream_nearest(player.global_position) - Vector3(2.8, 0, 0)
	_about.visible = old == null
	_about.text = _desc(kind) if works == null else works.wing_text()
	_turned = spot and spot[1] != BuildingData.faces_x(kind, p) or old != null and BuildingData.is_slim(kind) and old.faces != BuildingData.faces_x(kind, p)
	_ok_btn.text = ("Move here" if old else "Add wing" if works else "Build here") + UiStyle.key_hint("Enter")
	_turn_btn.visible = BuildingData.is_slim(kind) and (old == null or old.wings.is_empty())
	_set_pos(p if old or works else _find_free_near(p))
	if camera_rig:
		camera_rig.global_position = p if old or works else player.global_position


func _end_placing() -> void:
	fortress.construction.set_moving(null)
	fortress.construction.growing = null
	_placing = ""
	fortress.construction.placing = ""
	get_tree().call_group("hud", "queue_redraw")
	get_tree().call_group("forest", "open_view", Vector3.INF)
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
	if fortress.construction.moving or fortress.construction.growing:
		close()
	else:
		_show_list()


func _confirm() -> void:
	if _placing == "" or fortress.construction.place_blocker(_pos, _placing, _faces) != "":
		return
	var old: Building = fortress.construction.moving
	if old:
		if _pos != old.position or _faces != old.faces:
			fortress.construction.move(old, _pos, _faces)
			Sfx.play("pickup", -4.0)
		close()
		return
	var works: Building = fortress.construction.growing
	if works:
		fortress.construction.add_wing(works, _pos, _faces)
		Sfx.play("pickup", -4.0)
		close()
		return
	var b: Node3D = fortress.construction.add_site(_placing, _pos, _faces)
	Sfx.play("pickup", -4.0)
	get_tree().call_group("hud", "toast", "Site %s placed – builders are fetching %s" % [b.display_name(),
			BuildingData.cost_text(b.build_cost())])
	close()


## Nächste freie Stelle um p (höchstens 40 m weit): im Dorf die nächste passende Wabe, draußen spiralförmig auf
## dem Raster.
func _find_free_near(p: Vector3) -> Vector3:
	var r := 40.0 if _in_village(p) else 24.0   # draußen prüft jede Wabe auch Bäume und Felsen (teurer)
	var list: Array = Hex.centers_in(p.x - r, maxf(p.z - r, Hex.WALL_IN if _in_village(p) else Construction.OUTPOST_MIN.y), p.x + r, p.z + r)
	list.sort_custom(func(a, b): return a.distance_to(p) < b.distance_to(p))
	for c in list:
		var at: Array = fortress.construction.place(_placing, c)
		if fortress.construction.place_blocker(at[0], _placing, at[1]) == "":
			return at[0]
	return _clamp_area(p)


## Wird im Dorf gebaut (sonst draußen vor der Mauer, das kann nur die Fischerhütte)?
func _in_village(p := _pos) -> bool:
	return Hex.is_inside(p) or not BuildingData.is_outwork(_placing)


func _clamp_area(p: Vector3) -> Vector3:
	var h := Vector2.ONE * Building.SIZE / 2.0
	var mn := Construction.OUTPOST_MIN + h
	var mx := Construction.OUTPOST_MAX - h
	if _in_village(p):
		mn = Vector2(Construction.BUILD_MIN.x, Hex.WALL_IN + 0.2)
		mx = Construction.BUILD_MAX
	return Vector3(clampf(p.x, mn.x, mx.x), 0, clampf(p.z, mn.y, mx.y))


## Tür zur anderen Seite (Häuser wachsen mit ihren Nachbarn zusammen, die Tür muss frei bleiben).
func _turn() -> void:
	_turned = not _turned
	_set_pos(_free_pos)


func _set_pos(p: Vector3) -> void:
	_free_pos = _clamp_area(p)
	var at: Array = fortress.construction.place(_placing, _free_pos, _turned)
	_pos = at[0]
	_faces = at[1]
	var old: Building = fortress.construction.moving
	if old and _faces == old.faces and _free_pos.distance_to(old.position) < 0.9:
		_pos = old.position        # sein alter Platz gilt immer, auch wenn es heute anders einrasten würde
	get_tree().call_group("forest", "open_view", _pos)
	if _ghost:
		var w := BuildingData.walls(_pos, _faces)
		(_ghost.mesh as BoxMesh).size = Vector3(w.size.x, 2.0, w.size.y)
		_ghost.position = Vector3(_pos.x, 1.02, _pos.z)
		_ghost_door.position = Vector3(w.size.x / 2.0, -0.1, 0) if _faces else Vector3(0, -0.1, w.size.y / 2.0)
		_ghost_door.rotation.y = PI / 2.0 if _faces else 0.0
		for i in _ghost_wings.size():   # beim Versetzen kommen die Flügel mit
			_ghost_wings[i].position = old.wings[i].position - old.position
	var why: String = fortress.construction.place_blocker(_pos, _placing, _faces)
	var ok := why == ""
	var col := Color(0.35, 1.0, 0.45) if ok else Color(1.0, 0.35, 0.3)
	_ghost_mat.albedo_color = Color(col, 0.45)
	_plate_mat.albedo_color = Color(col, 0.3)
	_ok_btn.disabled = not ok
	if _hex_view:
		_draw_hexes()
	var works: Building = fortress.construction.growing
	var title: String = "New wing: " + works.display_name() if works else BuildingData.NAMES[_placing]
	_info.text = "%s – %s\n%s" % [title, "costs nothing, residents rebuild it here" if fortress.construction.moving else BuildingData.cost_text(fortress.construction.grow_cost(works, false) if works else _cost_of(_placing)),
			("There's room here. Drag or tap a hex to move." if _in_village()
			else "There's room here. Drag or tap to move.") if ok else "Not here: %s" % why]
	var joins: String = fortress.construction.quarter.joins(_placing, _pos, _faces) if ok and works == null else ""
	if joins != "":
		_info.text += "\nWall to wall with: " + joins
	# Nachbarn (Wunsch Max): wer würde hier direkt beliefern bzw. beliefert werden?
	var near: String = fortress.transport.near_partners_text(_placing, [_pos.x - 2.0, _pos.z - 2.0, _pos.x + 2.0, _pos.z + 2.0])
	if near != "" and works == null:
		_info.text += "\nDelivered directly (no stockpile): " + near
	# 60. Chat (Max): Viertel nur als Hinweis – bauen darf man überall
	var d: Array = Construction.district_of(_placing)
	if ok and works == null and not d.is_empty() and _in_village() and not (_pos.x >= d[1][0] and _pos.x <= d[1][2] and _pos.z >= d[1][1] and _pos.z <= d[1][3]):
		_info.text += "\nTip: fits better in the %s quarter (%s, highlighted)." % [d[0], d[2]]


## Die Waben rund um den Bauplatz (_draw_hexes) und die Vorschau (die Mauern).
func _make_helpers() -> void:
	_helpers = Node3D.new()
	fortress.add_child(_helpers)
	_hex_view = MeshInstance3D.new()
	_hex_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_helpers.add_child(_hex_view)
	_ghost = MeshInstance3D.new()        # die Mauern …
	_ghost_door = MeshInstance3D.new()   # … und die Tür
	var old: Building = fortress.construction.moving
	_ghost_wings = old.wings.map(func(_w): return MeshInstance3D.new()) if old else []
	for part in [[_ghost, Vector3.ONE, _helpers], [_ghost_door, Vector3(1.1, 1.8, 0.12), _ghost]] + range(_ghost_wings.size()).map(
			func(i): return [_ghost_wings[i], Vector3(old.wings[i].footprint().x, 2.0, old.wings[i].footprint().y), _ghost]):
		var box := BoxMesh.new()
		box.size = part[1]
		part[0].mesh = box
		part[0].material_override = _door_mat if part[0] == _ghost_door else _ghost_mat
		part[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part[2].add_child(part[0])


## 55. Chat: die kleinen Waben im Umkreis von 14 m um den Bauplatz – Umriss hell, besetzt, gesperrt oder mit Baum rot, der Platz
## des neuen Gebäudes grün (bzw. rot, wenn es dort nicht geht). Draußen gilt als besetzt, was andere Gebäude belegen.
func _draw_hexes() -> void:
	var z0 := Hex.WALL_IN if _in_village() else _pos.z - 14.0
	var near: Array = Hex.centers_in(_pos.x - 14.0, maxf(z0, _pos.z - 14.0), _pos.x + 14.0,
			_pos.z + 14.0 if _in_village() else minf(_pos.z + 14.0, Hex.WALL_OUT)).filter(
			func(c): return c.distance_to(_pos) < 14.0)
	var mine := {}
	var old: Building = fortress.construction.moving
	for q in old.wings if old else []:
		for c in BuildingData.plot_hexes(_placing, _pos + q.position - old.position, q.faces):
			mine[Hex.key(c)] = c
	for c in BuildingData.plot_hexes(_placing, _pos, _faces):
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
		return fortress.construction.hex_owner(c) != null or Construction.core_reason(c) != "" or not fortress.construction.is_free_ground(c, 0.0) \
				or get_tree().get_first_node_in_group("forest").trees_on([c]) != []
	for b in fortress.construction.parts():
		if BuildingData.is_outwork(b.kind):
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
	elif event is InputEventKey and event.pressed and event.keycode == KEY_R and _turn_btn.visible:
		_turn()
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
			_set_pos(_free_pos + step)
			get_viewport().set_input_as_handled()
