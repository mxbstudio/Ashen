## Gebäude-Menü vor Ort (57. Chat, Wunsch Max): steht der Held vor einem Gebäude, öffnet der Knopf „… öffnen“ (Taste E)
## dieses Menü (mit Knopf „Abholen“: wartende Ware in die Trage des Helden). Es schiebt sich von unten hoch, die Kamera rückt das Gebäude in die freie obere Hälfte. Inhalt je Art:
## Arbeiter (Plätze mit Rolle und Name, − / +), Grenze („Fällen bis 80 Holz“), Werkstatt: Aufträge, Vorrat halten,
## Werkzeug-Stufen · Ställe: Tiere, Junge, Halten bis, Schlachten, Tiere suchen · Kräutergarten: zum Obstgarten umbauen ·
## Festplatz: Dorffest · Wohnhäuser:
## wer hier wohnt · Friedhof: Gräber. Ganz unten: Verbessern und Schließen. Das Spiel pausiert solange.
extends Control

const Building := preload("res://scripts/fortress/building.gd")

var player: Node3D
var fortress: Node3D
var camera_rig: Node3D
var touch_controls: Control

var b: Node3D = null                # das offene Gebäude
var _sheet: Panel
var _box: VBoxContainer
var _foot: VBoxContainer
const TOP := 0.36                   # so viel vom Bildschirm bleibt oben frei (dort steht das Gebäude)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	visible = false
	gui_input.connect(func(e):   # Tippen oben ins Bild schließt
		if e is InputEventMouseButton and e.pressed and e.position.y < _sheet.position.y:
			close())
	_sheet = Panel.new()
	_sheet.add_theme_stylebox_override("panel", UiStyle.sheet())
	add_child(_sheet)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	var r: Array = UiStyle.SHEET_RAND
	scroll.offset_left = r[0] + 14
	scroll.offset_right = -r[2] - 14
	scroll.offset_top = r[1] + 4
	scroll.offset_bottom = -r[3] - 178
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sheet.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_box)
	_foot = VBoxContainer.new()
	_foot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_foot.offset_left = r[0] + 14
	_foot.offset_right = -r[2] - 14
	_foot.offset_top = -r[3] - 170
	_foot.offset_bottom = -r[3]
	_foot.add_theme_constant_override("separation", 8)
	_sheet.add_child(_foot)


func open(building: Node3D) -> void:
	b = building
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	_rebuild()


func close() -> void:
	visible = false
	b = null
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact")):
		close()
		get_viewport().set_input_as_handled()


## Platz des Blatts (Spalte, untere Bildschirmhälfte) und Kamera: das Gebäude in die Mitte des freien Streifens oben.
func _process(delta: float) -> void:
	if not visible or b == null or not is_instance_valid(b):
		return
	var vp := get_viewport_rect().size
	var col := UiStyle.column(vp)
	_sheet.position = Vector2(col.position.x + 8.0, vp.y * TOP)
	_sheet.size = Vector2(col.size.x - 16.0, vp.y * (1.0 - TOP) - 8.0)
	var cam: Camera3D = camera_rig.camera
	var want := Vector2(vp.x / 2.0, vp.y * TOP * 0.55)
	var d := cam.unproject_position(b.global_position) - want
	var mpp: float = cam.size / (vp.x if cam.keep_aspect == Camera3D.KEEP_WIDTH else vp.y)   # Meter je Bildpunkt
	var move: Vector3 = camera_rig.screen_to_ground(Vector2(d.x, d.y / sin(deg_to_rad(35.264))).normalized()) \
			* Vector2(d.x * mpp, d.y * mpp / sin(deg_to_rad(35.264))).length()
	camera_rig.global_position += move * (1.0 - exp(-10.0 * delta))


func _rebuild() -> void:
	for c in _box.get_children() + _foot.get_children():
		c.queue_free()
	var head := HBoxContainer.new()
	var t := UiStyle.label(b.display_name(), 36, Color(1, 0.83, 0.48))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var lv := UiStyle.label("Level %d of %d" % [b.level, b.max_level()], 22, Color(0.8, 0.85, 0.92))
	lv.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(lv)
	_box.add_child(head)
	var state := _state()
	_box.add_child(_text(state[0], 21, state[1]))
	if b.description(b.level) != "":
		_box.add_child(_text(b.description(b.level), 18, Color(1, 1, 1, 0.55)))
	_waiting()
	match b.kind:
		"workshop": _workshop()
		"festground": _feast()
		"house": _dwellers()
		"cemetery": _graves()
		"school": _school()
		"church": _relics()
		"farm": _fertilize()
		"storehouse": _store()
	if b.kind == "stall" and b.built:
		_choose_stall()
	if b.kind == "herbgarden":
		_to_orchard()
	if b.is_stall():
		_animals()
	_cart()
	_techs()
	_workers()
	_limit()
	_footer()
	UiStyle.pass_touch(_box)


## Zustand: arbeitet / ruht – Grund / baut gerade aus.
func _state() -> Array:
	if b.has_site_work():
		return ["being upgraded", Color(1, 0.85, 0.5)]
	if b.resting:
		return ["resting – %s" % b.rest_reason(), Color(1, 0.75, 0.5)]
	if b.needs_worker() and b.workers.is_empty():
		return ["nobody works here", Color(1, 0.6, 0.5)]
	return ["working" if b.needs_worker() else "", Color(0.62, 0.9, 0.62)]


# --- Abholen ---------------------------------------------------------------------------------------------------

## Was am Gebäude bereitliegt – Knopf „Abholen“ packt es in die Trage des Helden; am Feuer lädt er es ins
## Lager ab (Wunsch Max).
func _waiting() -> void:
	var parts := []
	for g in b.output:
		if b.output[g] >= 1.0:
			parts.append("%d %s" % [int(b.output[g]), Goods.name_of(g)])
	if parts.is_empty():
		return
	var room: int = Config.carry_capacity - player.carry_total()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := _text("Ready: %s\nCarrying %d/%d" % [", ".join(parts), player.carry_total(), Config.carry_capacity],
			20, Color(1, 0.9, 0.6))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var btn := UiStyle.button("Pick up" if room > 0 else "Hands full", Color(0.6, 0.9, 0.6), 22, Vector2(160, 62))
	btn.disabled = room <= 0
	btn.pressed.connect(func():
		var got: Dictionary = fortress.pick_up_from(b, player)
		var out := []
		for g in got:
			out.append("%d %s" % [got[g], Goods.name_of(g)])
		if not out.is_empty():
			get_tree().call_group("hud", "toast", "Carrying: %s – unload at the fire or the storehouse" % ", ".join(out))
		_rebuild())
	row.add_child(btn)
	_box.add_child(row)
	_box.add_child(_text("The workers take it to storage once there's a full load (by the end of the workday at the latest). "
			+ "Pick up: the hero takes it along right away (unload at the fire or storehouse).", 17, Color(1, 1, 1, 0.5)))


## 16.12. (Max): Vorratslager – Trage abladen und Waren aus dem Lager holen.
func _store() -> void:
	_box.add_child(_section("Carrying %d/%d" % [player.carry_total(), Config.carry_capacity]))
	if player.carry_total() > 0:
		var drop := UiStyle.button("Unload", Color(0.6, 0.9, 0.6), 22, Vector2(0, 62))
		drop.pressed.connect(func(): player.unload(); _rebuild())
		_box.add_child(drop)
	if player.carry_total() >= Config.carry_capacity:
		return
	_box.add_child(_text("Take (to carry):", 19, Color(1, 0.9, 0.6)))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for g in Goods.DEFS:
		var have: int = fortress.spendable("wood") if g == "holz" else int(fortress.amount(g))
		if have < 1:
			continue
		var btn := UiStyle.button("%s %d" % [Goods.name_of(g), have], Color(0.85, 0.75, 0.5), 18, Vector2(0, 56))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if ResourceLoader.exists(Building.WARE_ICON % g):
			btn.icon = load(Building.WARE_ICON % g)
			btn.expand_icon = false
		btn.pressed.connect(func():
			var n: int = fortress.take_out(g, player)
			if n > 0:
				get_tree().call_group("hud", "toast", "Carrying: %d %s" % [n, Goods.name_of(g)])
			_rebuild())
		grid.add_child(btn)
	_box.add_child(grid)


# --- Arbeiter ---------------------------------------------------------------------------------------------------

## Alle Plätze bis zur höchsten Stufe: Rolle – Name; noch nicht freigeschaltete gedämpft („ab Stufe 3“).
func _workers() -> void:
	var cap_max: int = b.capacity(b.max_level())
	if not b.needs_worker() or cap_max <= 0:
		return
	_box.add_child(_section("Workers %d of %d" % [b.workers.size(), b.capacity()]))
	for i in cap_max:
		var role: String = b.ROLES[b.kind][0] if b.ROLES.has(b.kind) else "Workers"
		var r: Array = b._role(i) if b.ROLES.has(b.kind) and i >= b._mains() else []
		if not r.is_empty():
			role = "%s (%s)" % [r[0], r[5]]
		if i >= b.capacity():
			var from: int = b.level + 1
			while from < b.max_level() and b.capacity(from) <= i:
				from += 1
			_box.add_child(_text("%d · %s – from level %d" % [i + 1, role, from], 19, Color(1, 1, 1, 0.4)))
			continue
		var who: String = b.workers[i].res_name if i < b.workers.size() and is_instance_valid(b.workers[i]) else "free"
		_box.add_child(_text("%d · %s – %s" % [i + 1, role, who], 20, Color(1, 1, 1, 0.9) if who != "free" else Color(1, 1, 1, 0.5)))
	var count: int = b.wanted_workers() if b.resting else b.workers.size()
	var free: int = fortress.free_count()
	_stepper("Workers here (free in the village: %d)" % free, str(count), count > 0, free > 0 and count < b.capacity(),
			func(s): fortress.change_building_workers(b, s))


# --- Grenze -----------------------------------------------------------------------------------------------------

func _limit() -> void:
	var g: String = b.limit_good()
	if g == "":
		return
	_box.add_child(_section("Limit"))
	var lim: int = b.limits.get(g, 0)
	var step := 10 if g in ["holz", "stein", "getreide", "pilze"] else 5
	var have := int(fortress.amount(g))
	_stepper("%s up to (in storage: %d)" % [Goods.name_of(g), have], str(lim) if lim > 0 else "off", lim > 0, true,
			func(s):
				var n: int = lim + s * step if lim > 0 else (ceili((have + 1.0) / step) * step if s > 0 else 0)
				if n <= 0:
					b.limits.erase(g)
				else:
					b.limits[g] = n
				b.update_need(fortress)
				fortress._assign_jobs())
	_box.add_child(_text("When this much is in storage, the building rests and its people help elsewhere. “off” = until storage is full.",
			17, Color(1, 1, 1, 0.5)))


# --- Werkstatt / Schmiede ---------------------------------------------------------------------------------------

func _workshop() -> void:
	if b.has_forge():
		_box.add_child(_section("Orders"))
		var hero := []
		for o in fortress.gear_orders:
			if not o["made"]:
				hero.append(GearData.DEFS[o["slot"]]["name"] if not o.has("word") else "Rune part")
		if not hero.is_empty():
			_box.add_child(_text("For the hero (takes priority): " + ", ".join(hero), 20, Color(1, 0.85, 0.5)))
		for g in GearData.WATCH:
			var d: Dictionary = GearData.WATCH[g]
			var n := int(fortress.watch_orders.get(g, 0))
			_stepper("%s for guards: %s\nin storage %d · worn %d · %s" % [d["name"], GearData.watch_effect_text(g),
					int(fortress.amount(g)), fortress.watch_worn(g), GearData.watch_cost_text(g)], str(n), n > 0, n < 20,
					func(s): fortress.order_watch(g, s))
		var auto := []
		if fortress.lanterns_wanted() > 0:
			auto.append("%d lanterns for torches" % fortress.lanterns_wanted())
		if fortress.spears_wanted() > 0:
			auto.append("%d spears for the guards" % fortress.spears_wanted())
		if not auto.is_empty():
			_box.add_child(_text("On its own: " + ", ".join(auto), 19, Color(0.8, 0.85, 0.95)))
		_box.add_child(_text("You order gear for the hero in the “Gear” menu.", 17, Color(1, 1, 1, 0.5)))
	_box.add_child(_section("Keep stock (when there are no orders)"))
	var goods := ["pfeile", "werkzeug"] if b.has_forge() else ["pfeile"]
	for g in goods:
		var v := int(b.target_of(g, fortress))
		var step := 10 if g == "pfeile" else 1
		_stepper("%s up to (have: %d)" % [Goods.name_of(g), int(fortress.amount(g))], str(v), v > 0, true,
				func(s): b.limits[g] = maxi(v + s * step, 0))
	_box.add_child(_text("Bows: %d made, %d of %d residents carry one – the workshop keeps making them until everyone has one."
			% [fortress.bows_total(), fortress.armed_count(), fortress.residents.size()], 18, Color(0.85, 0.8, 1)))
	_tools()


## Werkzeuge (vorher im Bewohner-Menü): schneller abbauen – höchstens bis zur Stufe der Werkstatt.
func _tools() -> void:
	_box.add_child(_section("Improve tools"))
	for kind in ["wood", "stone", "food"]:
		var lvl: int = fortress.tools[kind]
		var name: String = fortress.TOOL_NAMES[kind]
		var verb: String = fortress.TOOL_VERBS[kind]
		var text: String
		var block: String = fortress.tool_blocker(kind)
		if lvl >= 3:
			text = "%s level 3 – %s %d %% faster" % [name, verb, roundi((1.0 / fortress.tool_factor(kind) - 1.0) * 100)]
		else:
			text = "%s %d → %d: %s %d %% faster · %d wood, %d stone%s" % [name, lvl, lvl + 1, verb,
					roundi(Config.tool_speed_per_level * (lvl + 1) * 100), Config.tool_cost_wood[lvl],
					Config.tool_cost_stone[lvl], "" if block == "" else " (" + block + ")"]
		var btn := UiStyle.button(text, Color(0.85, 0.75, 0.5), 19, Vector2(0, 64))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = block != ""
		btn.pressed.connect(func(): fortress.upgrade_tool(kind); _rebuild())
		_box.add_child(btn)


# --- Ställe -----------------------------------------------------------------------------------------------------

## 16.12. (Max): leerer Stall – welche Tiere sollen hier wohnen? (gilt für immer)
func _choose_stall() -> void:
	_box.add_child(_section("Which animals?"))
	for k in Building.STALLS:
		var room: int = {"henhouse": Config.stall_hens, "pigsty": Config.stall_pigs, "sheepfold": Config.stall_sheep,
				"cattle": Config.stall_cattle}[k]
		var gives := ", ".join(Building.kind_outputs(k).map(func(g): return Goods.name_of(g)))
		var btn := UiStyle.button("%s – %d places: %s" % [Building.NAMES[k], room, gives], Color(0.85, 0.75, 0.5), 21, Vector2(0, 64))
		btn.pressed.connect(func(): fortress.choose_stall(b, k); _rebuild())
		_box.add_child(btn)
	_box.add_child(_text("The choice is permanent (to change: tear down and rebuild).", 18, Color(1, 1, 1, 0.55)))


## 16.12. (Max): Der Kräutergarten lässt sich zum Obstgarten umbauen (Stufe und Arbeiter bleiben).
func _to_orchard() -> void:
	_box.add_child(_section("Convert"))
	var why: String = fortress.convert_blocker("orchard", b.level)
	var btn := UiStyle.button("Convert to Orchard (%s)\n%s" % [Building.cost_text(fortress.convert_cost("orchard", b.level)),
			why if why != "" else "Fruit instead of healing herbs, level %d stays" % b.level], Color(0.85, 0.75, 0.5), 19, Vector2(0, 80))
	btn.disabled = why != ""
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.pressed.connect(func(): fortress.herb_to_orchard(b); _rebuild())
	_box.add_child(btn)
	_box.add_child(_text("Permanent. For healing herbs, build a new Herb Garden.", 18, Color(1, 1, 1, 0.55)))


func _animals() -> void:
	var parts := []
	for sp in b.animals:
		parts.append("%d %s" % [b.animals[sp], fortress.animal_name(sp, b.animals[sp])])
	_box.add_child(_section("Animals %d of %d places" % [b.animal_count(), b.stall_room()]))
	_box.add_child(_text(", ".join(parts) if not parts.is_empty() else "no animals in the stall", 20,
			Color(1, 1, 1, 0.9) if not parts.is_empty() else Color(1, 0.7, 0.5)))
	_toggle("Breed", b.breed, func(): b.breed = not b.breed)
	if b.kind != "henhouse":
		# 60. Chat: von „alle“ ließ sich nicht herunterschalten (Minus-Knopf gesperrt). Unterste Stufe = Zuchtbestand.
		var k: int = b.keep_room()
		var low: int = Config.butcher_keep * (2 if b.kind == "cattle" else 1)
		_stepper("Keep up to (above that, the stall slaughters on its own)", str(k) if b.keep > 0 else "all", k > low, b.keep > 0,
				func(s): b.keep = 0 if k + s >= b.stall_room() else maxi(k + s, low))
		for sp in b.animals:
			var can: bool = fortress.can_slaughter(sp)
			var btn := UiStyle.button("Slaughter %s: +%d meat" % [fortress.animal_name(sp), fortress.meat_of(sp)] if can
					else "%s: breeding pair stays" % fortress.animal_name(sp, 2), Color(1, 0.55, 0.45), 19, Vector2(0, 60))
			btn.disabled = not can
			btn.pressed.connect(func(): fortress.slaughter(sp); fortress.house_animals(); _rebuild())
			_box.add_child(btn)
	if fortress.SEARCH_NAMES.has(b.kind):   # 57. Chat: ein Arbeiter zieht los und bringt Tiere mit
		var why: String = fortress.search_blocked(b.kind)
		var btn := UiStyle.button("Search for %s – back by dusk\nChance now %d %% (the earlier, the better)%s%s" % [
				fortress.SEARCH_NAMES[b.kind], roundi(fortress.search_chance() * 100), "" if why == "" else "\n" + why,
				"\nThe 2nd worker searches on their own every morning." if b.workers.size() < 2 else ""], Color(0.6, 0.9, 0.6), 19, Vector2(0, 84))
		btn.disabled = why != ""
		btn.pressed.connect(func(): fortress.send_search(b.kind); _rebuild())
		_box.add_child(btn)


## Kloster: Reliquien (59. Chat).
func _relics() -> void:
	var r: Node3D = fortress.relics
	_box.add_child(_section("Relics %d of %d" % [r.kept, r.SPOTS.size()]))
	_box.add_child(_text("Every morning madness −%d, mood +%d for everyone" % [int(Config.relic_madness * r.kept),
			int(Config.relic_mood * r.kept)] if r.kept > 0 else "none yet", 20, Color(1, 0.85, 0.5)))
	_box.add_child(_text("%d still lie outside (glowing golden). Pick them up as you pass, then bring them here.%s" % [
			r.lying.size(), " You're carrying %d." % r.carried if r.carried > 0 else ""], 18, Color(1, 1, 1, 0.6)))


# --- Düngen mit Asche (16.12.) -----------------------------------------------------------------------------------

## Asche aus dem Aschefänger: jetzt düngen oder am Ende des Laufs als Erbe behalten – das entscheidet man hier.
func _fertilize() -> void:
	var btn := UiStyle.button(("✓ Fertilizing with ash" if b.fertilize else "Fertilize with ash") +
			"\n1 ash per harvest → +%d grain per field (in storage: %d ash)" % [Config.ash_fertilize,
			int(fortress.amount("asche"))], Color(0.75, 0.75, 0.72), 19, Vector2(0, 70))
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.pressed.connect(func(): b.fertilize = not b.fertilize; Sfx.play("pickup"); _rebuild())
	_box.add_child(btn)


# --- Karren (15.12., Wunsch Max) ----------------------------------------------------------------------------------

## Jedes Gebäude mit Arbeitern bringt seine Waren selbst ins Lager – mit eigenem Karren tragen sie mehr.
func _cart() -> void:
	if not b.needs_worker():
		return
	if b.cart:
		_box.add_child(_text("✓ Cart – workers carry %d× as much" % roundi(Config.cart_factor), 20, Color(0.62, 0.9, 0.62)))
		return
	var why := "not enough wood" if fortress.spendable("wood") < Config.cart_wood else (
			"not enough iron" if fortress.amount("eisen") < Config.cart_iron else "")
	var ok := why == ""
	var btn := UiStyle.button("Get a cart: workers carry %d× as much\n%d wood, %d iron%s" % [roundi(Config.cart_factor),
			Config.cart_wood, Config.cart_iron, "" if ok else " (" + why + ")"], Color(0.85, 0.75, 0.5), 19, Vector2(0, 70))
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.disabled = not ok
	btn.pressed.connect(func(): fortress.buy_cart(b); Sfx.play("pickup"); _rebuild())
	_box.add_child(btn)


# --- Techniken (59. Chat, Vorbild Age of Empires 2) -------------------------------------------------------------

func _techs() -> void:
	var ids: Array = fortress.TECHS.keys().filter(func(id): return fortress.TECHS[id][1] == b.kind)
	if ids.is_empty():
		return
	_box.add_child(_section("Techniques"))
	for id in ids:
		var t: Array = fortress.TECHS[id]
		if fortress.has_tech(id):
			_box.add_child(_text("✓ %s – %s" % [t[0], t[4]], 20, Color(0.62, 0.9, 0.62)))
			continue
		var why: String = fortress.tech_blocker(id, b)
		var cost: Array = t[3].keys().map(func(g): return "%d %s" % [t[3][g], Goods.name_of(g)])
		var btn := UiStyle.button("%s: %s\n%s%s" % [t[0], t[4], ", ".join(cost), "" if why == "" else " (" + why + ")"],
				Color(0.85, 0.75, 0.5), 19, Vector2(0, 70))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = why != ""
		btn.pressed.connect(func(): fortress.buy_tech(id, b); Sfx.play("pickup"); _rebuild())
		_box.add_child(btn)


# --- Kampfschule (59. Chat) --------------------------------------------------------------------------------------

## Neue Reichweiten-Formen kaufen und Formen auf Stufe II/III heben (16.12.) – bezahlt mit Ware aus dem Lager.
## Jede Form steht als Karte daneben (Waben in Schadensfarben).
func _school() -> void:
	var bar: Node = player.skill_bar
	_box.add_child(_section("Learn shapes"))
	_box.add_child(_text("Every attack starts with one shape. A learned shape works for all attacks shown under its card " +
			"(Bar menu, card below the slot). Hexes: yellow 25 %, orange 50 %, red 75 %, purple 100 % damage.", 17, Color(1, 1, 1, 0.5)))
	var grid := _card_grid()
	for f in SkillData.FORMS:
		var v: Array = SkillData.FORMS[f]
		var head := "%s: %s" % [v[0], SkillData.FORM_DESC[f]]
		var row := _card_row(grid, f, 1, bar)
		if bar.bought_forms.has(f):
			_in_row(row, _text("✓ " + head, 20, Color(0.62, 0.9, 0.62)))
		elif v[2] > b.level:
			_in_row(row, _text("%s – from level %d" % [head, v[2]], 19, Color(1, 1, 1, 0.4)))
		else:
			_buy(head, Config.school_form_cost, func(): bar.bought_forms.append(f), row)
	_box.add_child(_section("Raise shapes (levels II and III)"))
	grid = _card_grid()
	var own: Array = bar.levels.keys().filter(func(id): return SkillData.SKILL_FORMS.has(id))
	var shapes: Array = bar.bought_forms.duplicate()
	for id in own:
		if not shapes.has(SkillData.base_form(id)):
			shapes.push_front(SkillData.base_form(id))
	for f in shapes:
		var lv: int = bar.form_level(f)
		var row := _card_row(grid, f, mini(lv + 1, 3))
		if lv >= 3:
			_in_row(row, _text("✓ %s III" % SkillData.form_name(f), 20, Color(0.62, 0.9, 0.62)))
		elif lv == 2 and b.level < 2:
			_in_row(row, _text("%s III – from Training Yard level 2" % SkillData.form_name(f), 19, Color(1, 1, 1, 0.4)))
		else:
			var cost := {}
			for g in Config.school_boost_cost:
				cost[g] = Config.school_boost_cost[g] * lv
			_buy("Raise %s to level %s" % [SkillData.form_name(f), SkillData.ROMAN[lv + 1]], cost,
					func(): bar.form_levels[f] = lv + 1, row)


## Zwei große Form-Karten je Reihe, mittig (Max, 16.12.); darunter jeweils Text oder Knopf.
func _card_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 18)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(grid)
	return grid


## users_of: mit Leiste zeigt die Karte die Zeichen der eigenen Skills, die die Form nutzen können (17.12., Idee Max).
func _card_row(grid: GridContainer, f: String, lvl: int, bar: Node = null) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = 310
	col.add_theme_constant_override("separation", 8)
	var card := FormCard.make(f, lvl, Vector2(240, 336))
	if bar:
		var all: Array = SkillData.users_of(f)
		card.users = all.filter(func(id): return bar.levels.has(id))
		card.others = all.size() - card.users.size()
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(card)
	grid.add_child(col)
	return col


## Text oder Knopf unter der Karte, volle Breite.
func _in_row(row: VBoxContainer, c: Control) -> void:
	if c is Label:
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(c)


## Knopf „Text · Kosten“; zieht die Ware ab und baut neu auf.
func _buy(text: String, cost: Dictionary, f: Callable, parent: VBoxContainer = null) -> void:
	var parts := []
	var ok := true
	for g in cost:
		parts.append("%d %s" % [cost[g], Goods.name_of(g)])
		ok = ok and fortress.amount(g) >= cost[g]
	var btn := UiStyle.button("%s\n%s%s" % [text, ", ".join(parts), "" if ok else " (not enough in storage)"],
			Color(0.85, 0.75, 0.5), 19, Vector2(0, 70))
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.disabled = not ok
	btn.pressed.connect(func():
		for g in cost:
			fortress.add_good(g, -cost[g])
		f.call()
		Sfx.play("pickup")
		_rebuild())
	if parent:
		_in_row(parent, btn)
	else:
		_box.add_child(btn)


# --- Festplatz, Wohnhäuser, Friedhof ----------------------------------------------------------------------------

func _feast() -> void:
	var why: String = fortress.feast_blocker()
	var btn := UiStyle.button("Hold a village feast\n%d food + %d ale → mood +%d for %s days" % [Config.feast_food,
			Config.feast_beer, int(Config.feast_mood), str(Config.feast_days)], Color(0.95, 0.8, 0.55), 20, Vector2(0, 80))
	btn.disabled = why != ""
	btn.pressed.connect(func(): fortress.plan_feast(); _rebuild())
	_box.add_child(btn)
	if why != "":
		_box.add_child(_text(why, 18, Color(1, 1, 1, 0.55)))


func _dwellers() -> void:
	var names := []
	for h in fortress.huts:
		if h.get_meta("wabe", null) == b:
			for r in h.residents:
				if is_instance_valid(r):
					names.append(r.res_name + (" (child)" if r.is_child() else ""))
	_box.add_child(_section("%d live here" % names.size()))
	_box.add_child(_text(", ".join(names) if not names.is_empty() else "nobody yet", 20))


func _graves() -> void:
	if b.burial_text() != "":
		_box.add_child(_text(b.burial_text(), 20, Color(0.8, 0.85, 0.95)))
	var names: Array = fortress.graves.map(func(g): return str(g[0]))
	_box.add_child(_section("Graves (%d)" % names.size()))
	_box.add_child(_text(", ".join(names) if not names.is_empty() else "none yet", 20, Color(0.75, 0.75, 0.8)))


# --- Verbessern und Schließen -----------------------------------------------------------------------------------

func _footer() -> void:
	var up: Button
	if b.can_improve():
		var ok: bool = fortress.can_build(b)
		var why: String = fortress.improve_blocker(b)
		var nl: int = b.level + 1
		var text := "Upgrade %s → %s (%s)\n%s" % [b.display_name(), _goal(nl), fortress.improve_cost_text(b),
				_gain(nl) if ok else
				(why if why != "" else "Not enough wood – %d stay for the fire" % Config.fire_wood_reserve)]
		up = UiStyle.button(text, Color(0.9, 0.6, 0.25), 19, Vector2(0, 96))
		up.disabled = not ok
		up.pressed.connect(func(): fortress.build(b); _rebuild())
	else:
		up = UiStyle.button("Choose the animals first" if b.kind == "stall" else "Highest level reached", Color(0.5, 0.5, 0.5), 20,
				Vector2(0, 96))
		up.disabled = true
	up.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	up.clip_text = true
	_foot.add_child(up)
	var done := UiStyle.button("Close" + UiStyle.key_hint("E"), Color(0.6, 0.7, 0.8), 22, Vector2(0, 54))
	done.pressed.connect(close)
	_foot.add_child(done)


## Was der Ausbau bringt: neue Rolle, sonst mehr Plätze, sonst die Beschreibung der Stufe.
func _gain(nl: int) -> String:
	if b.role_unlock_text(nl) != "":
		return b.role_unlock_text(nl).strip_edges()
	if b.capacity(nl) > b.capacity():
		return "%d → %d jobs" % [b.capacity(), b.capacity(nl)]
	return b.description(nl)


func _goal(nl: int) -> String:
	match b.kind:
		"kitchen": return "Tavern" if nl == 2 else "Tavern level %d" % (nl - 1)
		"workshop": return "Smithy" if nl == 2 else "Smithy level %d" % (nl - 1)
		"bakery": if nl == 2: return "Mill"
		"house": return "%d houses%s" % [b.house_count(nl), " timber-framed" if nl >= Config.house_fine_level else ""]
	return "Level %d" % nl


# --- Bausteine --------------------------------------------------------------------------------------------------

func _section(text: String) -> Label:
	var l := UiStyle.label(text, 30, Color(1, 0.66, 0.38))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


func _text(text: String, size := 20, c := Color(1, 1, 1, 0.9)) -> Label:
	var l := UiStyle.label(text, size, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


## Zeile „Text … [−] Wert [+]“; f bekommt −1 oder +1, danach wird neu aufgebaut.
func _stepper(text: String, value: String, can_minus: bool, can_plus: bool, f: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := _text(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	for s in [-1, 1]:
		var btn := UiStyle.button("−" if s < 0 else "+", Color(1, 0.6, 0.4) if s < 0 else Color(0.5, 0.9, 0.5), 30, Vector2(72, 62))
		btn.disabled = not (can_minus if s < 0 else can_plus)
		btn.pressed.connect(func(): f.call(s); _rebuild())
		row.add_child(btn)
		if s < 0:
			var v := UiStyle.label(value, 26, Color(1, 0.9, 0.6))
			v.custom_minimum_size = Vector2(76, 0)
			row.add_child(v)
	_box.add_child(row)


func _toggle(text: String, on: bool, f: Callable) -> void:
	var row := HBoxContainer.new()
	var l := _text(text, 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var btn := UiStyle.button("on" if on else "off", Color(0.6, 1, 0.6) if on else Color(0.6, 0.6, 0.65), 22, Vector2(110, 58))
	btn.pressed.connect(func(): f.call(); _rebuild())
	row.add_child(btn)
	_box.add_child(row)
