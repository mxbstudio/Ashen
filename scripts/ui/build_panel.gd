## Baumenü (Etappe 4 der Mauer). Knopf „Bauen“ oben links (Taste N).
## 1. Liste: Gebäude neu bauen, Ruinen reparieren, laufende Baustellen (aufgeben).
## 2. Setzen: Das Raster im Lager wird sichtbar, die Vorschau (grün = passt, rot = kein Platz) lässt sich
##    mit dem Finger verschieben (ziehen oder auf eine Stelle tippen), dann „Hier bauen“.
##    Am PC: Pfeile/WASD verschieben um ein Feld, Enter baut, Esc geht zurück.
## 3. Wege (17. Chat): eigener Mal-Modus – mit dem Finger über die Felder fahren legt Feld für Feld einen Weg
##    (1 Stein je Feld, sofort), Knopf „Entfernen“ schaltet um (Stein kommt zurück). Am Bildrand wandert die Kamera mit.
## Das Spiel ist pausiert, solange das Menü offen ist. Bezahlt wird nicht sofort:
## Träger bringen das Material vom Lagerplatz zur Baustelle, dann bauen freie Bewohner.
extends Control

const Building := preload("res://scripts/fortress/building.gd")

@export var player: Node3D
@export var fortress: Node3D
@export var touch_controls: Control
@export var camera_rig: Node3D

var _open_button: Button
var _menu: Control
var _box: VBoxContainer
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
# --- Wege malen (17. Chat) ---
var _road_row: HBoxContainer
var _road_mode_btn: Button
var _road_type_btn: Button         # 23. Chat: Belag Kies / Pflaster
var _road_type := 1                # 1 = Kies, 2 = Pflaster
var _road_erase := false
var _road_last := Vector3.INF      # letzte bemalte Stelle beim Ziehen (Lücken füllen)
var _road_finger := Vector2.INF    # Fingerstelle (Kamera am Bildrand)
var _road_done := 0                # in diesem Durchgang gelegt (+) bzw. entfernt
var _road_note := ""
var _cam_follow := true            # Kamera folgt der Vorschau (beim Wege-Malen nur nach Pfeiltasten)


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
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	UiStyle.keep_in_column(scroll, 24)
	scroll.offset_top = 60
	scroll.offset_bottom = -150
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_menu.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_box)
	var done := UiStyle.button("Fertig", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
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
	_ok_btn = UiStyle.button("Hier bauen" + UiStyle.key_hint("Enter"), Color(0.4, 0.95, 0.45), 30, Vector2(0, 100))
	_ok_btn.pressed.connect(_confirm)
	_back_btn = UiStyle.button("Zurück" + UiStyle.key_hint("Esc"), Color(0.9, 0.6, 0.45), 30, Vector2(0, 100))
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
	# Wege: Legen / Entfernen umschalten (über den beiden Knöpfen)
	_road_row = HBoxContainer.new()
	_road_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	UiStyle.keep_in_column(_road_row, 24)
	_road_row.offset_top = -250
	_road_row.offset_bottom = -165
	_road_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_road_mode_btn = UiStyle.button("", Color(0.85, 0.8, 0.5), 24, Vector2(0, 80))
	_road_mode_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_road_mode_btn.add_to_group("touch_blockers")
	_road_mode_btn.pressed.connect(func():
		_road_erase = not _road_erase
		_road_info())
	_road_row.add_child(_road_mode_btn)
	_road_type_btn = UiStyle.button("", Color(0.75, 0.8, 0.9), 24, Vector2(0, 80))
	_road_type_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_road_type_btn.add_to_group("touch_blockers")
	_road_type_btn.pressed.connect(func():
		_road_type = 2 if _road_type == 1 else 1
		_road_info())
	_road_row.add_child(_road_type_btn)
	_road_row.visible = false
	_place_ui.add_child(_road_row)
	# Knopf zum Öffnen (oben links neben „Lager“)
	_open_button = UiStyle.button("Bauen" + UiStyle.key_hint("N"), Color(0.95, 0.7, 0.35), 18, Vector2(130, 54))
	_open_button.add_to_group("touch_blockers")
	_open_button.pressed.connect(open)
	_open_button.visible = false
	add_sibling.call_deferred(_open_button)
	for m in [_ghost_mat, _plate_mat, _plot_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.no_depth_test = m == _plate_mat


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(delta: float) -> void:
	var show: bool = player.is_alive() and not visible and not get_tree().paused
	if _open_button.visible != show:
		_open_button.visible = show
	UiStyle.place_in_row(_open_button, 3)
	if _placing == "road" and camera_rig and _touch_index != -1 and _road_finger != Vector2.INF:
		# Wege malen: Finger am Bildrand → Kamera wandert mit (und malt dabei weiter)
		var vs := get_viewport().get_visible_rect().size
		var edge := minf(vs.x, vs.y) * 0.12
		var d := Vector2.ZERO
		if _road_finger.x < edge: d.x = -1.0
		elif _road_finger.x > vs.x - edge: d.x = 1.0
		if _road_finger.y < edge: d.y = -1.0
		elif _road_finger.y > vs.y - edge: d.y = 1.0
		if d != Vector2.ZERO:
			var g0 := _ground(vs / 2.0)
			var g1 := _ground(vs / 2.0 + d * 100.0)
			var dir := (g1 - g0)
			dir.y = 0
			camera_rig.global_position += dir.normalized() * 9.0 * delta
			_road_paint(_ground(_road_finger))
	elif _placing != "" and camera_rig and _cam_follow:
		# Kamera folgt der Vorschau (das Spiel ist pausiert, die Kamera bewegt sich sonst nicht)
		var w := 1.0 - exp(-8.0 * delta)
		camera_rig.global_position = camera_rig.global_position.lerp(_pos, w)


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
	_box.add_child(UiStyle.label("Bauen", 40, Color(1, 0.85, 0.5)))
	_box.add_child(UiStyle.label("Wähle ein Gebäude und setze es auf das Raster im Lager. Bezahlt wird nicht sofort: "
			+ "Träger bringen das Material vom Lagerplatz, dann bauen freie Bewohner (nur in der Arbeitszeit).",
			20, Color(1, 1, 1, 0.6)))
	_box.add_child(UiStyle.label("Im Lager: %d Holz (davon %d fürs Feuer) · %d Stein" % [int(fortress.wood),
			mini(int(fortress.wood), Config.fire_wood_reserve), int(fortress.stone)], 22, Color(1, 0.9, 0.6)))
	_box.add_child(_section("Ruinen reparieren (günstiger)"))
	for r in fortress.WorldScript.RUINS:
		var kind: String = fortress.RUIN_REPAIR[r["id"]]
		var b := _site_for_ruin(r["id"])
		var name: String = r["name"].replace("Ruine: ", "")
		name = name[0].to_upper() + name.substr(1)
		if b == null:
			var cost: Dictionary = Building.RUIN_COST[r["id"]]
			_box.add_child(_entry("%s reparieren → %s" % [name, Building.NAMES[kind]], Building.cost_text(cost),
					Color(0.8, 0.75, 0.6), _repair.bind(r["id"])))
		elif b.built:
			_box.add_child(_note("%s: repariert (%s)" % [name, b.display_name()]))
		else:
			_box.add_child(_note("%s: wird repariert" % name))
	# Wege (17. Chat)
	_box.add_child(_section("Wege"))
	_box.add_child(_entry("Wege vor der Mauer legen / entfernen", "Kies: %d Stein je Feld (+%d %%) · Pflaster: %d Stein (+%d %%) – sofort. Bewohner und Held laufen darauf schneller, darauf wird nicht gebaut. Im Dorf sind die Wabenkanten die Wege: Kies entsteht dort von selbst an jeder Wabe mit Gebäude." % [
			Config.road_cost, int(roundf(Config.road_speed_gravel * 100.0)), Config.road_cost_paved, int(roundf(Config.road_speed * 100.0))],
			Color(0.8, 0.78, 0.7), _start_placing.bind("road"), Vector2i(fortress.paths_out.road_count, 0)))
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
				_box.add_child(_note("Kleine Wachtürme: alle %d gebaut bzw. in Bau" % Config.outposts_max))
				continue
			if kind == "tower" and fortress.free_towers() >= Config.towers_free_max:
				_box.add_child(_note("Zweiter Wachturm: schon gebaut bzw. in Bau"))
				continue
			var c := _cost_of(kind)
			_box.add_child(_entry(Building.NAMES[kind], "%s – %s" % [Building.cost_text(c), _desc(kind)],
					cols[gi % cols.size()], _pal_hint if kind == "palisade" else _start_placing.bind(kind), _counts(kind)))
		for kind in locked:
			_box.add_child(_entry(Building.NAMES[kind], "%s · %s" % [fortress.kind_needs_text(kind), _desc(kind)],
					Color(0.42, 0.42, 0.42), func(): pass, Vector2i(-1, 0), true))
	_lantern_rows()
	var list: Array = fortress.sites()
	if not list.is_empty():
		_box.add_child(_section("Baustellen"))
		var pal := list.filter(func(b): return b.kind == "palisade")
		for s in list:
			if s.kind != "palisade":
				_box.add_child(_site_row(s))
		if not pal.is_empty():
			_box.add_child(_pal_sites_row(pal))
	UiStyle.pass_touch(_box)


## Laternen (elfter Chat): eine Fackel zur Laterne ausbauen lassen – die Schmiede macht sie, ein Bewohner setzt sie ein.
func _lantern_rows() -> void:
	var torches: Array = get_tree().get_nodes_in_group("torches").filter(func(t): return t.built)
	if torches.is_empty() or not fortress.has_built("smithy"):
		return
	_box.add_child(_section("Fackeln zu Laternen ausbauen"))
	_box.add_child(_note("Die Schmiede macht eine Laterne aus %d Eisen und %d Brettern, ein Bewohner setzt sie ein. Sie brennt Holzkohle – 1 Holzkohle hält %d× so lange wie 1 Holz –, leuchtet etwas weiter, und Lichtfresser brauchen doppelt so lange.%s" % [
			Config.lantern_iron, Config.lantern_boards, int(Config.lantern_burn_factor),
			"" if fortress.has_built("smithy") else " (Noch keine Schmiede!)"]))
	for t in torches:
		if t.lantern:
			_box.add_child(_note("%s: fertig" % t.title()))
		elif t.lantern_wanted:
			_box.add_child(_note("%s: Laterne bestellt%s" % [t.title(), " – liegt im Lager, wird gebracht" if fortress.amount("laterne") >= 1.0 else ""]))
		else:
			var btn := UiStyle.button("%s → Laterne (%d Eisen, %d Bretter)" % [t.title(), Config.lantern_iron, Config.lantern_boards],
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
		var small := UiStyle.label("gebaut" if counts.y == 0 else "+%d im Bau" % counts.y, 14,
				Color(1, 1, 1, 0.5) if counts.y == 0 else Color(1, 0.8, 0.45, 0.9))
		n.add_child(small)
		row.add_child(n)
	return wrap


## Wie oft gibt es das schon? (Wunsch Max, elfter Chat) – [gebaut, im Bau], Ruinen zählen nicht mit.
func _counts(kind: String) -> Vector2i:
	var c := Vector2i.ZERO
	for b in fortress.buildings:
		if b.kind == kind and b.ruin_id == "":
			if b.built:
				c.x += 1
			else:
				c.y += 1
	return c


func _site_for_ruin(id: String) -> Node3D:
	for b in fortress.buildings:
		if b.ruin_id == id:
			return b
	return null


func _cost_of(kind: String) -> Dictionary:
	return Building.kind_cost(kind)


func _desc(kind: String) -> String:
	match kind:
		"kitchen": return "1 Arbeitsplatz: kocht Getreide zu Brei (Getreide ist roh nicht essbar). Mit Farm vor Ort zum Gasthaus verbessern"
		"farm": return "Hof in einer ganzen Wabe, ringsum Felder als Keile: Stufe 1 = 2, jede Stufe 2 mehr (bis 6). Bauern säen und ernten – %d Getreide je Beet, direkt vom Hof ins Lager" % Config.field_yield
		"house": return "Wohnwabe: Brunnen und 2 Häuser für je %d Bewohner – jede Stufe ein Haus mehr (bis 6), ab Stufe %d Fachwerk (Stimmung +%d). Braucht eine ganze Wabe" % [
				Config.hut_places, Config.house_fine_level, int(Config.timber_mood)]
		"garden": return "1 Arbeitsplatz: Gemüse (ohne Saatgut)"
		"cattle": return "Für Ochsen und Kühe (%d Plätze), 1 Melker: Milch; überzählige Rinder geben Fleisch und Häute" % Config.stall_cattle
		"pigsty": return "Für Schweine (%d Plätze), 1 Hirte: vermehren sich; überzählige geben Fleisch und Häute" % Config.stall_pigs
		"henhouse": return "Für Hühner (%d Plätze), 1 Hühnermagd: Eier" % Config.stall_hens
		"bakery": return "Mit Handmühle: %s (braucht Brennholz). Ausbau mit Mühle (ab Zimmerei): Getreide → Mehl → mehr Brot, schneller" % Building.recipe_text(kind)
		"brewery": return "%s – zum Essen ein Bier hebt die Stimmung (+%d)" % [Building.recipe_text(kind), int(Config.beer_mood)]
		"sawmill": return "%s – Bretter für Mine, Schmiede und Fachwerkhaus" % Building.recipe_text(kind)
		"charcoal": return "Kohlenmeiler: %s – für Rennofen und Schmiede" % Building.recipe_text(kind)
		"mine": return "Nur direkt an der Mauer: 1 Eisenerz alle %d s aus dem Fels darunter" % int(Config.mine_seconds)
		"smelter": return "%s – danach kann die Werkstatt zur Schmiede ausgebaut werden" % Building.recipe_text(kind)
		"smithy": return "%s – endlich Nachschub an Werkzeug" % Building.recipe_text(kind)
		"workshop": return "Bögen und Pfeile aus Holz. Ausbau zur Schmiede (ab Rennofen, + %d Stein, %d Bretter): Werkzeug, Speere, Laternen, Ausrüstung" % [
				Config.cost_smithy_stone, Config.cost_smithy_boards]
		"sheepfold": return "Für Schafe (%d Plätze), 1 Schäfer: Stoff (aus der Wolle). Ein Hirte bringt %d Schafe, sobald er steht" % [
				Config.stall_sheep, Config.sheep_arrive]
		"quarry": return "Nur direkt an der Mauer: Stein"
		"tannery": return "%s – Häute aus den Ställen werden Leder: für Kleidung (Stimmung) und die Schmiede" % Building.recipe_text(kind)
		"church": return "Große Kirche (braucht eine ganze Wabe): Stimmung +%d für alle, Trauer vergeht schneller" % int(Config.church_mood)
		"orchard": return "1 Obstbauer: Obst (noch eine Sorte Essen, verdirbt langsam)"
		"fishpond": return "1 Fischer: Fisch aus dem eigenen Teich (verdirbt langsam)"
		"festground": return "Maibaum und Tische: hier feiert das Dorf das Dorffest (im Lager-Menü ansetzen)"
		"herbgarden": return "1 Kräuterfrau: Heilkräuter für die Heiler"
		"cemetery": return "Die Gräber ziehen hierher (%d Plätze). Trauer vergeht schneller, Trauernde besuchen das Grab. 1 Totengräber bestattet die Toten (Trauerfeier) und pflegt die Gräber" % Config.cemetery_graves
		"infirmary": return "Heiler (2 Plätze): lernen hier, laufen mit der Patrouille hinaus und heilen Bewohner, Wachen und Patrouillen"
		"guardhouse": return "Patrouillen (2 Plätze): mit Speer und Bogen aus dem Lager draußen vor der Mauer unterwegs, schützen die Sammler"
		"woodcutter": return "2 Holzfäller: fällen Bäume bis %d m um die Hütte – am besten am Hain" % int(Config.hut_radius)
		"gatherer": return "2 Sammler: sammeln Pilze bis %d m um die Hütte – am besten am Hain" % int(Config.hut_radius)
		"storehouse": return "+%d Platz für Holz, Nahrung und Stein" % Config.storehouse_bonus
		"scrapyard": return "1 Arbeitsplatz: Holz aus Trümmern"
		"mushroom": return "1 Arbeitsplatz: Pilze"
		"workshop": return "1 Arbeitsplatz: Bögen (braucht Holz)"
		"tavern": return "Bewohner essen hier besser"
		"carts": return "1 Karrenfahrer: fährt große Ladungen (bis %d) – Ernte, Baumaterial. Mit Ochsen schneller" % Config.cart_capacity
		"outpost": return "Draußen vor der Mauer (mit Abstand zueinander): bis zu %d Turmwachen schießen in der Arbeitszeit von oben, die Fackel hält Kriecher fern. Material wird hinausgetragen" % Config.outpost_guards
		"fisherhut": return "Draußen am Bach (Ostrand): %d Fischer fangen bei Tag mehr Fisch als der Teich im Dorf – aber ungeschützt. Patrouillen in der Nähe geben Begleitschutz" % Config.fisherhut_places
		"orepit": return "Draußen an einer Erzader (Graue Klippen, ganz im Nordosten): %d Bergleute holen bei Tag Eisenerz, doppelt so schnell wie die Mine – aber ungeschützt. Patrouillen in der Nähe geben Begleitschutz" % Config.orepit_places
		"palisade": return "Nur auf den Sechseck-Seiten der Feuerstellen draußen: auf eine Seite stellen, Knopf „Palisade“ rechts (Taste P) setzt die ganze Seite (%d Holz) – oder nimmt sie wieder weg. Wege bleiben frei, Bäume und Felsen roden die Bauleute zuerst. Hält Gegner und Bewohner auf: eine Seite offen lassen! Gegner schlagen sich nach kurzer Zeit durch (%d Leben je Seite), zerschlagene Stücke bauen Bewohner für %d Holz je Stück wieder auf" % [
				Config.cost_palisade * roundi(Config.hex_radius / 2.0), int(Config.palisade_hp), Config.palisade_repair_wood]
		"tower": return "Zweiter Wachturm (zusätzlich zur Wachhaus-Ruine) auf einer Wabenecke: mehr Plätze für Schützen, der Held kann hinauf. Am besten nah ans Tor"
	return ""


func _site_row(s: Node3D) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var c: Dictionary = s.build_cost()
	var t: String = s.display_name() + (" (Ruine)" if s.ruin_id != "" else "")
	if s.materials_complete():
		t += "\nwird gebaut – %d %%" % roundi(s.site_fraction() * 100.0)
	else:
		var parts := []
		for g in c:
			parts.append("%s %d/%d" % [Goods.name_of(g), int(s.input.get(g, 0.0)), c[g]])
		t += "\nMaterial: " + " · ".join(parts)
	var l := UiStyle.label(t, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var x := UiStyle.button("Aufgeben", Color(1, 0.5, 0.4), 20, Vector2(140, 70))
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


func _repair(id: String) -> void:
	var b: Node3D = fortress.add_site(fortress.RUIN_REPAIR[id], Vector3.ZERO, id)
	get_tree().call_group("hud", "toast", "Baustelle an der Ruine: %s – Träger bringen %s" % [b.display_name(),
			Building.cost_text(b.build_cost())])
	_rebuild()


# --- Setzen -----------------------------------------------------------------------

func _start_placing(kind: String) -> void:
	_placing = kind
	_road_row.visible = kind == "road"
	_road_type_btn.visible = kind == "road"
	fortress.paths.set_highlight(true)
	fortress.paths_out.set_highlight(true)
	_cam_follow = kind != "road"
	_ok_btn.text = ("Fertig" if kind == "road" else "Hier bauen") + UiStyle.key_hint("Enter")
	_road_erase = false
	if kind == "road":
		fortress.paths.refresh(0.0)    # Sperrflächen auf den neuesten Stand (das Spiel ist pausiert)
		fortress.paths_out.refresh(0.0)
		_road_erase = false
		_road_done = 0
		_road_note = ""
	_menu.visible = false
	_place_ui.visible = true
	_make_helpers()
	touch_controls.visible = false   # Joystick und Knöpfe stören beim Setzen
	var p: Vector3 = player.global_position + player.facing * 4.0
	if kind == "mine" or kind == "quarry":
		p.z = fortress.BUILD_MIN.y + 2.0   # Mine und Steinbruch gehören an die Mauer
	elif kind == "orepit":
		p = Vector3(32, 0, -80)             # 23. Chat: an die Erzadern in den Grauen Klippen
	elif Building.is_outwork(kind):
		p = Vector3(43, 0, -24) if player.global_position.z > -17.0 or player.global_position.x < 30.0 else ZoneDefs.stream_nearest(player.global_position) - Vector3(2.8, 0, 0)
	elif kind == "outpost" and player.global_position.z > -17.0:
		p = Vector3(10, 0, -24)             # draußen vor der Mauer
	if kind == "road":
		if p.z > fortress.BUILD_MIN.y - 1.0:
			p = Vector3(clampf(p.x, -20.0, 20.0), 0, -20.0)   # 34. Chat: Wege nur noch vor der Mauer
		_free_pos = _clamp_area(p)
		_road_cursor(_free_pos)
		_road_info()
	else:
		_free_pos = _find_free_near(p)
		_set_pos(_free_pos)
	if camera_rig:
		camera_rig.global_position = player.global_position


func _end_placing() -> void:
	if _placing == "road" and _road_done != 0:
		get_tree().call_group("hud", "toast", ("%d Wegfelder gelegt" % _road_done) if _road_done > 0 else ("%d Wegfelder entfernt" % -_road_done))
	_placing = ""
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


func _back_to_list() -> void:
	_show_list()


func _confirm() -> void:
	if _placing == "road":
		close()
		return
	if _placing == "" or fortress.place_blocker(_pos, _placing) != "":
		return
	var b: Node3D = fortress.add_site(_placing, _pos)
	Sfx.play("pickup", -4.0)
	get_tree().call_group("hud", "toast", "Baustelle %s angelegt – Träger bringen %s" % [b.display_name(),
			Building.cost_text(b.build_cost())])
	close()


## Nächste freie Stelle um p: im Dorf die nächste freie Wabe (Wachturm: Ecke), draußen spiralförmig auf dem Raster.
func _find_free_near(p: Vector3) -> Vector3:
	if _in_village():
		var list: Array = Hex.centers_in(fortress.BUILD_MIN.x, Hex.WALL_IN, fortress.BUILD_MAX.x, fortress.BUILD_MAX.y)
		if _placing == "tower":
			var vs := []
			for c in list:
				for v in Hex.corners(c):
					vs.append(Vector3(v.x, 0, v.y))
			list = vs
		list.sort_custom(func(a, b): return a.distance_to(p) < b.distance_to(p))
		for c in list:
			var q: Vector3 = fortress.place_pos(_placing, c)
			if fortress.place_blocker(q, _placing) == "":
				return q
		return fortress.place_pos(_placing, p)
	var c0 := _snap(_clamp_area(p))
	for ring in 12:
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var q := _snap(_clamp_area(c0 + Vector3(dx, 0, dz) * fortress.GRID))
				if fortress.place_blocker(q, _placing) == "":
					return q
	return c0


## 34. Chat: alles außer den Gebäuden draußen steht im Dorf in Waben (der Wachturm auf einer Ecke).
func _in_village() -> bool:
	return _placing != "road" and not Building.is_outside_kind(_placing)


func _clamp_area(p: Vector3) -> Vector3:
	var h := Vector2.ONE * Building.SIZE / 2.0
	var mn: Vector2 = fortress.area_min(_placing)
	var mx: Vector2 = fortress.area_max(_placing)
	if _placing == "road":
		h = Vector2.ONE * fortress.GRID / 2.0
		mn = fortress.OUTPOST_MIN     # 34. Chat: Wege legt man nur noch vor der Mauer
		mx = fortress.OUTPOST_MAX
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
	var title: String = Building.NAMES[_placing]
	_info.text = "%s – %s\n%s" % [title, Building.cost_text(_cost_of(_placing)),
			("Hier ist Platz. Ziehen oder auf eine Wabe tippen zum Verschieben." if _in_village()
			else "Hier ist Platz. Ziehen oder tippen zum Verschieben.") if ok else "Nicht hier: %s" % why]
	# Nachbarn (Wunsch Max): wer würde hier direkt beliefern bzw. beliefert werden?
	var near: String = fortress.near_partners_text(_placing, [_pos.x - 2.0, _pos.z - 2.0, _pos.x + 2.0, _pos.z + 2.0])
	if near != "":
		_info.text += "\nDirekt beliefert (ohne Lagerplatz): " + near


## Im Dorf: alle Waben (frei = hell, besetzt/Kern = rot), draußen das 2-m-Raster mit den gesperrten Flächen; dazu die
## Vorschau (im Dorf: die ganze Wabe, darin das Haus bzw. die Felder der Farm).
func _make_helpers() -> void:
	_helpers = Node3D.new()
	fortress.add_child(_helpers)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.albedo_color = Color(1, 0.95, 0.8, 0.22)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.albedo_color = Color(1, 0.3, 0.25, 0.16)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	if _in_village():
		for c in Hex.centers_in(fortress.BUILD_MIN.x, Hex.WALL_IN, fortress.BUILD_MAX.x, fortress.BUILD_MAX.y):
			var cs: Array = Hex.corners(c)
			for i in 6:
				var a: Vector2 = cs[i]
				var b: Vector2 = cs[(i + 1) % 6]
				if a.y < Hex.WALL_IN + 0.01 and b.y < Hex.WALL_IN + 0.01:
					continue
				a.y = maxf(a.y, Hex.WALL_IN)
				b.y = maxf(b.y, Hex.WALL_IN)
				im.surface_add_vertex(Vector3(a.x, 0.05, a.y))
				im.surface_add_vertex(Vector3(b.x, 0.05, b.y))
			if _placing != "tower" and fortress.place_blocker(Hex.anchor(c), _placing) != "":
				var q := MeshInstance3D.new()
				q.mesh = _hex_plate()
				q.rotation.y = PI / 6.0    # Ecken in x-Richtung wie die Waben
				q.material_override = bm
				q.position = c + Vector3(0, 0.03, 0)
				q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_helpers.add_child(q)
	else:
		var mn: Vector2 = fortress.area_min(_placing) if _placing != "road" else fortress.OUTPOST_MIN
		var mx: Vector2 = fortress.area_max(_placing) if _placing != "road" else fortress.OUTPOST_MAX
		var x := mn.x
		while x <= mx.x + 0.01:
			im.surface_add_vertex(Vector3(x, 0.04, mn.y))
			im.surface_add_vertex(Vector3(x, 0.04, mx.y))
			x += fortress.GRID
		var z := mn.y
		while z <= mx.y + 0.01:
			im.surface_add_vertex(Vector3(mn.x, 0.04, z))
			im.surface_add_vertex(Vector3(mx.x, 0.04, z))
			z += fortress.GRID
		for a in fortress.blocked_areas():
			var q := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(a[2] - a[0], a[3] - a[1])
			q.mesh = pm
			q.material_override = bm
			q.position = Vector3((a[0] + a[2]) / 2.0, 0.03, (a[1] + a[3]) / 2.0)
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_helpers.add_child(q)
	im.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = im
	grid.material_override = gm
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_helpers.add_child(grid)
	_ghost = Node3D.new()
	_helpers.add_child(_ghost)
	var plate := MeshInstance3D.new()
	if _in_village() and _placing != "tower":
		plate.mesh = _hex_plate()
		plate.rotation.y = PI / 6.0
	else:
		var pl := PlaneMesh.new()
		pl.size = Vector2(fortress.GRID, fortress.GRID) if _placing == "road" else Vector2(Building.SIZE, Building.SIZE)
		plate.mesh = pl
	plate.material_override = _plate_mat
	plate.position.y = 0.03
	_ghost.add_child(plate)
	if _placing == "farm":
		_plot_mat.albedo_color = Color(0.95, 0.8, 0.35, 0.35)
		for s in Building.PLOT_ORDER.slice(0, 2):
			var g := MeshInstance3D.new()
			g.mesh = Building.wedge_mesh(s)
			g.material_override = _plot_mat
			g.position.y = 0.035
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ghost.add_child(g)
	if _placing == "road":
		return                         # Wege: nur das Feld
	var house := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(2, 4, 2) if _placing == "tower" else Vector3(1.8, 3.4, 1.8) if _placing == "outpost" \
			else Vector3(4.4, 5.0, 7.4) if _placing == "church" else Vector3(1.4, 1.6, 1.4) if _placing == "house" \
			else Vector3(3.4, 2.0, 3.0)
	house.mesh = hb
	house.material_override = _ghost_mat
	house.position.y = hb.size.y / 2.0
	house.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost.add_child(house)


## Flaches Sechseck in Wabengröße (Mitte im Ursprung, Ecken in x-Richtung).
static func _hex_plate() -> CylinderMesh:
	var cm := CylinderMesh.new()
	cm.top_radius = Hex.radius() - 0.1
	cm.bottom_radius = cm.top_radius
	cm.height = 0.02
	cm.radial_segments = 6
	cm.rings = 1
	return cm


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
	if _placing == "road":
		_road_input(event)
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
			var step: Vector3 = Vector3(dir.x * 1.5 * Hex.radius(), 0, dir.y * Hex.height()) if _in_village() \
					else Vector3(dir.x, 0, dir.y) * fortress.GRID
			_set_pos(_pos + step)
			get_viewport().set_input_as_handled()


# --- Wege malen (17. Chat) ------------------------------------------------------------

func _road_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1 and not _over_button(event.position):
			_touch_index = event.index
			_road_finger = event.position
			_road_last = Vector3.INF
			_road_note = ""
			_road_paint(_ground(event.position))
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch_index:
			_touch_index = -1
			_road_finger = Vector2.INF
			_road_last = Vector3.INF
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_road_finger = event.position
		_road_paint(_ground(event.position))
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_road_last = Vector3.INF
		_road_paint(_pos)            # am PC: Enter legt/entfernt am Rahmen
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
			_cam_follow = true
			var p := _clamp_area(_pos + Vector3(dir.x, 0, dir.y) * fortress.GRID)
			_road_cursor(p)
			_road_info()
			get_viewport().set_input_as_handled()


## Rahmen auf das Rasterfeld unter p setzen.
func _road_cursor(p: Vector3) -> void:
	var paths: Node3D = fortress.paths_for(p)
	var i: int = paths.idx_at(p - fortress.global_position)
	if i < 0:
		return
	_pos = paths.center_of(i) + fortress.global_position
	if _ghost:
		_ghost.position = _pos + Vector3(0, 0.02, 0)


## Von der letzten Stelle bis p alle Felder legen bzw. entfernen (in kleinen Schritten, damit keine Lücken bleiben).
func _road_paint(p: Vector3) -> void:
	var from := p if _road_last == Vector3.INF else _road_last
	var dist := Vector2(p.x - from.x, p.z - from.z).length()
	var n := maxi(1, int(ceilf(dist / 0.5)))
	var changed := {}
	var last_i := -2
	var last_paths: Node3D = null
	for k in n + 1:
		var q := from.lerp(p, float(k) / n)
		var paths: Node3D = fortress.paths_for(q)   # 23. Chat: Dorf oder draußen
		var i: int = paths.idx_at(q - fortress.global_position)
		if paths != last_paths:
			last_i = -2
			last_paths = paths
		if i == last_i or i < 0:
			continue
		if last_i >= 0 and last_i % paths.w != i % paths.w and last_i / paths.w != i / paths.w:
			# schräg weiter: ein Feld dazwischen, damit der Weg nicht nur an den Ecken zusammenhängt
			# (beim Entfernen: das Feld dazwischen, auf dem ein Weg liegt)
			var mid: int = (last_i / paths.w) * paths.w + i % paths.w
			if (paths.has_road(mid) == false) if _road_erase else (paths.road_blocker(mid, _road_type) != ""):
				mid = (i / paths.w) * paths.w + last_i % paths.w
			if _road_cell(paths, mid):
				changed[paths] = true
		last_i = i
		if _road_cell(paths, i):
			changed[paths] = true
		if _road_note != "":
			break
	_road_last = p
	_road_cursor(p)
	for pp in changed:
		pp.repaint()
	if not changed.is_empty():
		Sfx.play("pickup", -14.0)
	_road_info()


## Ein Feld legen bzw. entfernen. true = geändert. Kies lässt sich zu Pflaster ausbauen (bezahlt wird der Unterschied).
func _road_cell(paths: Node3D, i: int) -> bool:
	if paths == fortress.paths:
		_road_note = "Im Dorf sind die Wabenkanten die Wege – hier wird nichts gelegt."
		return false
	var had: int = paths.road_type(i)
	if _road_erase:
		if had == 0:
			return false
		paths.set_road(i, 0)
		fortress.add_good("stein", paths.road_price(had))
		_road_done -= 1
		return true
	if paths.road_blocker(i, _road_type) != "":
		return false
	var cost: int = paths.road_price(_road_type) - (paths.road_price(had) if had > 0 else 0)
	if fortress.amount("stein") < cost:
		_road_note = "Kein Stein mehr im Lager!"
		return false
	fortress.add_good("stein", -cost)
	paths.set_road(i, _road_type)
	_road_done += 1
	return true


func _road_info() -> void:
	var paths: Node3D = fortress.paths_for(_pos)
	_road_mode_btn.text = "Entfernen (→ Legen)" if _road_erase else "Legen (→ Entfernen)"
	_road_type_btn.text = "Belag: %s (→ %s)" % [paths.road_name(_road_type), paths.road_name(3 - _road_type)]
	_road_type_btn.visible = not _road_erase
	var col := Color(1.0, 0.55, 0.3) if _road_erase else Color(0.35, 1.0, 0.45)
	var i: int = paths.idx_at(_pos - fortress.global_position)
	if not _road_erase and paths.road_blocker(i, _road_type) != "" and not paths.has_road(i):
		col = Color(1.0, 0.35, 0.3)
	_plate_mat.albedo_color = Color(col, 0.35)
	_ok_btn.disabled = false
	_info.text = "Wege – %s: %d Stein je Feld (+%d %%) · im Lager: %d Stein · %d Wegfelder%s\n%s%s" % [paths.road_name(_road_type),
			paths.road_price(_road_type), int(roundf(paths.road_bonus(_road_type) * 100.0)),
			int(fortress.amount("stein")), fortress.paths.road_count + fortress.paths_out.road_count,
			" (vor der Mauer)" if paths == fortress.paths_out else "",
			"Mit dem Finger über die Wegfelder fahren: der Weg verschwindet, der Stein kommt zurück." if _road_erase
			else "Mit dem Finger über die Felder fahren: Feld für Feld entsteht ein Weg. Am Bildrand wandert die Kamera mit.",
			("\n" + _road_note) if _road_note != "" else ""]


# --- Palisade (31. Chat, Wunsch Max: „einfach dort, wo der Held steht“) -------------------------------------

## Gesetzt wird mit dem Knopf „Palisade“ rechts (place_buttons.gd) – hier nur der Hinweis dazu.
func _pal_hint() -> void:
	close()
	get_tree().call_group("hud", "toast", "Palisade: auf eine Sechseck-Seite einer Feuerstelle draußen stellen – dann erscheint rechts der Knopf „Palisade“ (ganze Seite)%s" % UiStyle.key_hint("P"), 5.0)


## Baustellen der Palisade: eine Zeile für alle (sonst wird die Liste sehr lang).
func _pal_sites_row(list: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var l := UiStyle.label("Palisade: %d Stücke im Bau" % list.size(), 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var x := UiStyle.button("Alle aufgeben", Color(1, 0.5, 0.4), 20, Vector2(170, 70))
	x.pressed.connect(func():
		for b in list:
			if is_instance_valid(b):
				fortress.cancel_site(b)
		_rebuild())
	row.add_child(x)
	return row
