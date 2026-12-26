## Gebäude-Menü vor Ort (57. Chat, Wunsch Max): steht der Held vor einem Gebäude, öffnet der Knopf „… öffnen“ (Taste E)
## dieses Menü (mit Knopf „Abholen“: wartende Ware in die Trage des Helden). Es schiebt sich von unten hoch, die Kamera rückt das Gebäude in die freie obere Hälfte. Inhalt je Art:
## Arbeiter (Plätze mit Rolle und Name, − / +), Grenze („Fällen bis 80 Holz“), Werkstatt: Aufträge, Vorrat halten,
## Werkzeug-Stufen · Ställe: Tiere, Junge, Halten bis, Schlachten, Tiere suchen · Kräutergarten: zum Obstgarten umbauen ·
## Festplatz: Dorffest · Wohnhäuser:
## wer hier wohnt · Friedhof: Gräber. Ganz unten: Verbessern und Schließen. Das Spiel pausiert solange.
extends Control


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
		"altar":
			_pray()
			_relics()
		"farm": _fertilize()
		"storehouse": _store()
	if b.kind == "stall" and b.built:
		_choose_stall()
	if b.is_stall():
		_animals()
	_cart()
	_orders()
	_techs()
	_workers()
	_limit()
	_footer()
	UiStyle.pass_touch(_box)


## Zustand: arbeitet / ruht – Grund / baut gerade aus.
func _state() -> Array:
	if b.has_site_work() or b._rise:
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
	var room: int = player.capacity() - player.carry_total()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := _text("Ready: %s\nCarrying %d/%d" % [", ".join(parts), player.carry_total(), player.capacity()],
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
	_box.add_child(_section("Carrying %d/%d" % [player.carry_total(), player.capacity()]))
	if player.carry_total() > 0 or not player.goods.is_empty():
		var drop := UiStyle.button("Unload", Color(0.6, 0.9, 0.6), 22, Vector2(0, 62))
		drop.pressed.connect(func(): player.unload(); _rebuild())
		_box.add_child(drop)
	if player.carry_total() >= player.capacity():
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
		if ResourceLoader.exists(BuildingSigns.WARE_ICON % g):
			btn.icon = load(BuildingSigns.WARE_ICON % g)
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
		var role: String = BuildingStaff.ROLES[b.kind][0] if BuildingStaff.ROLES.has(b.kind) else "Workers"
		var r: Array = b.staff._role(i) if BuildingStaff.ROLES.has(b.kind) and i >= b.staff._mains() else []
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
	var free: int = fortress.labor.free_count()
	_stepper("Workers here (free in the village: %d)" % free, str(count), count > 0, free > 0 and count < b.capacity(),
			func(s): fortress.labor.change_building_workers(b, s))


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
				fortress.labor._assign_jobs())
	_box.add_child(_text("When this much is in storage, the building rests and its people help elsewhere. “off” = until storage is full.",
			17, Color(1, 1, 1, 0.5)))


# --- Werkstatt / Schmiede ---------------------------------------------------------------------------------------

func _workshop() -> void:
	if b.has_forge():
		_box.add_child(_section("Orders"))
		var hero := []
		for o in fortress.crafting.gear_orders:
			if not o["made"]:
				hero.append(GearData.DEFS[o["slot"]]["name"])
		if not hero.is_empty():
			_box.add_child(_text("For the hero (takes priority): " + ", ".join(hero), 20, Color(1, 0.85, 0.5)))
		_box.add_child(_text("You order gear for the hero in the “Gear” menu.", 17, Color(1, 1, 1, 0.5)))
		_box.add_child(_section("Arming the guards (on its own, in this order)"))
		var posts: int = fortress.defense.guard_slots()
		for g in ["speere"] + GearData.WATCH.keys():
			var have: int = posts - fortress.defense.guards_need(g, b)
			_box.add_child(_text("Spear: a guard needs one · 1 Iron + 1 Wood\n%d of %d guards" % [have, posts] if g == "speere"
					else "%s: %s · %s\n%d of %d guards" % [GearData.WATCH[g]["name"], GearData.watch_effect_text(g),
					GearData.watch_cost_text(g), have, posts], 20, Color(0.6, 0.9, 0.6) if have >= posts else Color(0.8, 0.85, 0.95)))
		if fortress.amount("werkzeug") < Config.smithy_spears_from_tools:
			_box.add_child(_text("Starts once %d tools are in storage." % Config.smithy_spears_from_tools, 17, Color(1, 0.85, 0.5)))
	_box.add_child(_section("Keep stock (when there are no orders)"))
	var goods := ["pfeile", "werkzeug"] if b.has_forge() else ["pfeile"]
	for g in goods:
		var v := int(b.target_of(g, fortress))
		var step := 10 if g == "pfeile" else 1
		_stepper("%s up to (have: %d)" % [Goods.name_of(g), int(fortress.amount(g))], str(v), v > 0, true,
				func(s): b.limits[g] = maxi(v + s * step, 0))
	_box.add_child(_text("Bows: %d made, %d of %d residents carry one – the workshop keeps making them until everyone has one."
			% [fortress.defense.bows_total(), fortress.defense.armed_count(), fortress.residents.size()], 18, Color(0.85, 0.8, 1)))
	_tools()


## Werkzeuge (vorher im Bewohner-Menü): schneller abbauen – höchstens bis zur Stufe der Werkstatt.
func _tools() -> void:
	var cr: Crafting = fortress.crafting
	_box.add_child(_section("Hero's lantern · grade %d" % cr.lantern_grade))
	if cr.lantern_grade <= Config.lantern_glass.size():
		var why := cr.lantern_blocker()
		var cost := ", ".join(cr.lantern_cost().keys().map(func(g): return "%d %s" % [cr.lantern_cost()[g], Goods.name_of(g)]))
		var lamp := UiStyle.button("Grind the glass → grade %d · %s%s" % [cr.lantern_grade + 1, cost, "" if why == "" else " (%s)" % why],
				Color(1.0, 0.6, 0.3), 19, Vector2(0, 64))
		lamp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lamp.disabled = why != ""
		lamp.pressed.connect(func(): cr.grind_lantern(); _rebuild())
		_box.add_child(lamp)
	_box.add_child(_text("Black glass lies in The Ossuary, a crypt north of the gate. Each grade holds off one more level of darkness down there.",
			17, Color(1, 1, 1, 0.5)))
	_box.add_child(_section("Improve tools"))
	for kind in ["wood", "stone", "food"]:
		var lvl: int = fortress.crafting.tools[kind]
		var name: String = Crafting.TOOL_NAMES[kind]
		var verb: String = Crafting.TOOL_VERBS[kind]
		var text: String
		var block: String = fortress.crafting.tool_blocker(kind)
		if lvl >= 3:
			text = "%s level 3 – %s %d %% faster" % [name, verb, roundi((1.0 / fortress.crafting.tool_factor(kind) - 1.0) * 100)]
		else:
			text = "%s %d → %d: %s %d %% faster · %d wood, %d stone%s" % [name, lvl, lvl + 1, verb,
					roundi(Config.tool_speed_per_level * (lvl + 1) * 100), Config.tool_cost_wood[lvl],
					Config.tool_cost_stone[lvl], "" if block == "" else " (" + block + ")"]
		var btn := UiStyle.button(text, Color(0.85, 0.75, 0.5), 19, Vector2(0, 64))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = block != ""
		btn.pressed.connect(func(): fortress.crafting.upgrade_tool(kind); _rebuild())
		_box.add_child(btn)


# --- Ställe -----------------------------------------------------------------------------------------------------

## 16.12. (Max): leerer Stall – welche Tiere sollen hier wohnen? (gilt für immer)
func _choose_stall() -> void:
	_box.add_child(_section("Which animals?"))
	for k in BuildingData.STALLS:
		var room: int = {"henhouse": Config.stall_hens, "pigsty": Config.stall_pigs, "sheepfold": Config.stall_sheep,
				"cattle": Config.stall_cattle}[k]
		var gives := ", ".join(BuildingData.kind_outputs(k).map(func(g): return Goods.name_of(g)))
		var btn := UiStyle.button("%s – %d places: %s" % [BuildingData.NAMES[k], room, gives], Color(0.85, 0.75, 0.5), 21, Vector2(0, 64))
		btn.pressed.connect(func(): fortress.construction.choose_stall(b, k); _rebuild())
		_box.add_child(btn)
	_box.add_child(_text("The choice is permanent (to change: tear down and rebuild).", 18, Color(1, 1, 1, 0.55)))


func _animals() -> void:
	var parts := []
	for sp in b.animals:
		parts.append("%d %s" % [b.animals[sp], fortress.livestock.animal_name(sp, b.animals[sp])])
	_box.add_child(_section("Animals %d of %d places" % [b.animal_count(), b.stall_room()]))
	_box.add_child(_text(", ".join(parts) if not parts.is_empty() else "no animals in the stall", 20,
			Color(1, 1, 1, 0.9) if not parts.is_empty() else Color(1, 0.7, 0.5)))
	_mule()
	_toggle("Breed", b.breed, func(): b.breed = not b.breed)
	if b.kind != "henhouse":
		# 60. Chat: von „alle“ ließ sich nicht herunterschalten (Minus-Knopf gesperrt). Unterste Stufe = Zuchtbestand.
		var k: int = b.keep_room()
		var low: int = Config.butcher_keep * (2 if b.kind == "cattle" else 1)
		_stepper("Keep up to (above that, the stall slaughters on its own)", str(k) if b.keep > 0 else "all", k > low, b.keep > 0,
				func(s): b.keep = 0 if k + s >= b.stall_room() else maxi(k + s, low))
		for sp in b.animals:
			var can: bool = fortress.livestock.can_slaughter(sp)
			var btn := UiStyle.button("Slaughter %s: +%d meat" % [fortress.livestock.animal_name(sp), fortress.livestock.meat_of(sp)] if can
					else "%s: breeding pair stays" % fortress.livestock.animal_name(sp, 2), Color(1, 0.55, 0.45), 19, Vector2(0, 60))
			btn.disabled = not can
			btn.pressed.connect(func(): fortress.livestock.slaughter(sp); fortress.livestock.house_animals(); _rebuild())
			_box.add_child(btn)
	if Livestock.SEARCH_NAMES.has(b.kind):   # 57. Chat: ein Arbeiter zieht los und bringt Tiere mit
		var why: String = fortress.livestock.search_blocked(b.kind)
		var btn := UiStyle.button("Search for %s – back by dusk\nChance now %d %% (the earlier, the better)%s%s" % [
				Livestock.SEARCH_NAMES[b.kind], roundi(fortress.livestock.search_chance() * 100), "" if why == "" else "\n" + why,
				"\nThe 2nd worker searches on their own every morning." if b.workers.size() < 2 else ""], Color(0.6, 0.9, 0.6), 19, Vector2(0, 84))
		btn.disabled = why != ""
		btn.pressed.connect(func(): fortress.livestock.send_search(b.kind); _rebuild())
		_box.add_child(btn)


## Packtier (26.12.): eins für den Helden, ab Stall Stufe 2.
func _mule() -> void:
	var mule := fortress.mule as PackMule
	if is_instance_valid(mule) and mule.is_alive():
		_box.add_child(_text("✓ Pack mule – carries %d/%d" % [mule.total(), Config.mule_capacity], 20, Color(0.62, 0.9, 0.62)))
	elif b.level < 2:
		_box.add_child(_text("Pack mule – from level 2", 19, Color(1, 1, 1, 0.4)))
	else:
		_buy("Pack mule: follows you outside and carries %d\nIt is blind, but it hears enemies in the dark" % Config.mule_capacity,
				Config.mule_cost, func(): fortress.add_mule(b.global_position + Vector3(0, 0, 3)))


## Holzaltar (18.12.): der Held betet einmal am Tag.
func _pray() -> void:
	if not b.built:
		return
	if b.level > Building.MAX_LEVEL and b.path == "b":
		return   # Black Chapel: beruhigt den Helden nicht mehr
	var done: bool = b.prayed_day >= fortress.day
	var btn := UiStyle.button("Prayed today – come back tomorrow" if done else "Pray: madness −%d\nkneel %d s (moving breaks the prayer)" % [
			int(Config.altar_madness[clampi(b.level, 1, 3) - 1]), int(Config.pray_seconds)], Color(0.8, 0.7, 1.0), 20, Vector2(0, 76))
	btn.disabled = done
	var altar := b   # close() leert b
	btn.pressed.connect(func(): close(); player.pray(altar))
	_box.add_child(btn)


## Altar: Reliquien (59. Chat; 19.12. vom Kloster hierher).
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
	var btn := UiStyle.button(("✓ Fertilizing with ash" if b.farming.fertilize else "Fertilize with ash") +
			"\n1 ash per harvest → +%d grain per field (in storage: %d ash)" % [Config.ash_fertilize,
			int(fortress.amount("asche"))], Color(0.75, 0.75, 0.72), 19, Vector2(0, 70))
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.pressed.connect(func(): b.farming.fertilize = not b.farming.fertilize; Sfx.play("pickup"); _rebuild())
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
	btn.pressed.connect(func(): fortress.crafting.buy_cart(b); Sfx.play("pickup"); _rebuild())
	_box.add_child(btn)


# --- Nachtarbeit und Vorrang (18.12., Max: Wirtschaft effektiver) ------------------------------------------------

func _orders() -> void:
	if not b.needs_worker() or not b.built:
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if not BuildingData.is_outwork(b.kind) and b.hut_kind() == "":   # draußen kommen nachts Gegner
		var nw := UiStyle.button(("✓ Night work" if b.night_work else "Night work") +
				"\nrested workers keep going (%d %% speed), mood drops" % roundi(Config.overtime_speed * 100),
				Color(0.55, 0.6, 0.95), 18, Vector2(0, 70))
		nw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nw.pressed.connect(func(): b.night_work = not b.night_work; Sfx.play("pickup"); _rebuild())
		row.add_child(nw)
	var pr := UiStyle.button(("✓ Priority" if b.priority else "Priority") + "\nworkers and materials come here first",
			Color(0.95, 0.7, 0.35), 18, Vector2(0, 70))
	pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.pressed.connect(func(): b.priority = not b.priority; Sfx.play("pickup"); fortress.labor._assign_jobs(); _rebuild())
	row.add_child(pr)
	_box.add_child(row)


# --- Techniken (59. Chat, Vorbild Age of Empires 2) -------------------------------------------------------------

func _techs() -> void:
	var ids: Array = Crafting.TECHS.keys().filter(func(id): return Crafting.TECHS[id][1] == b.kind)
	if ids.is_empty():
		return
	_box.add_child(_section("Techniques"))
	for id in ids:
		var t: Array = Crafting.TECHS[id]
		if fortress.crafting.has_tech(id):
			_box.add_child(_text("✓ %s – %s" % [t[0], t[4]], 20, Color(0.62, 0.9, 0.62)))
			continue
		var why: String = fortress.crafting.tech_blocker(id, b)
		var cost: Array = t[3].keys().map(func(g): return "%d %s" % [t[3][g], Goods.name_of(g)])
		var btn := UiStyle.button("%s: %s\n%s%s" % [t[0], t[4], ", ".join(cost), "" if why == "" else " (" + why + ")"],
				Color(0.85, 0.75, 0.5), 19, Vector2(0, 70))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = why != ""
		btn.pressed.connect(func(): fortress.crafting.buy_tech(id, b); Sfx.play("pickup"); _rebuild())
		_box.add_child(btn)


## Knopf „Text · Kosten“; zieht die Ware ab und baut neu auf.
func _buy(text: String, cost: Dictionary, f: Callable) -> void:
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
	_box.add_child(btn)


# --- Festplatz, Wohnhäuser, Friedhof ----------------------------------------------------------------------------

func _feast() -> void:
	var why: String = fortress.life.feast_blocker()
	var btn := UiStyle.button("Hold a village feast\n%d food + %d ale → mood +%d for %s days" % [Config.feast_food,
			Config.feast_beer, int(Config.feast_mood), str(Config.feast_days)], Color(0.95, 0.8, 0.55), 20, Vector2(0, 80))
	btn.disabled = why != ""
	btn.pressed.connect(func(): fortress.life.plan_feast(); _rebuild())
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
	var names: Array = fortress.life.graves.map(func(g): return str(g[0]))
	_box.add_child(_section("Graves (%d)" % names.size()))
	_box.add_child(_text(", ".join(names) if not names.is_empty() else "none yet", 20, Color(0.75, 0.75, 0.8)))


# --- Verbessern und Schließen -----------------------------------------------------------------------------------

func _footer() -> void:
	var up: Button
	if b.level == Building.MAX_LEVEL and b.can_improve() and BuildingData.PATHS.has(b.kind):
		_paths()
		up = UiStyle.button("Two paths to level 4: choose above", Color(0.5, 0.5, 0.5), 20, Vector2(0, 60))
		up.disabled = true
	elif b.can_improve():
		var ok: bool = fortress.construction.can_build(b)
		var why: String = fortress.construction.improve_blocker(b)
		var nl: int = b.level + 1
		var text := "Upgrade %s → %s (%s)\n%s" % [b.display_name(), _goal(nl), fortress.construction.improve_cost_text(b),
				_gain(nl) if ok else
				(why if why != "" else "Not enough wood – %d stay for the fire" % Config.fire_wood_reserve)]
		up = UiStyle.button(text, UiStyle.EMBER, 19, Vector2(0, 96), true)
		up.disabled = not ok
		up.pressed.connect(func(): fortress.construction.build(b); _rebuild())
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


## Vierte Stufe: zwei Wege, einer davon für den Rest des Laufs. Der erste Tipp wählt aus, erst der zweite baut.
var _way := ""

func _paths() -> void:
	_box.add_child(_section("Level 4: choose one path"))
	_box.add_child(_text("The choice is final. Bosses of night %d and %d carry an Ember Heart (you have %d)" % [Config.boss_night_every,
			Config.boss_night_every * 2, int(fortress.amount("herz"))], 18, Color(1, 1, 1, 0.6)))
	var why: String = fortress.missing_text(Config.path_cost)
	for w: String in ["a", "b"]:
		var sure: bool = _way == b.kind + w and why == ""
		var btn := UiStyle.button("%s\n%s\n%s" % [BuildingData.PATHS[b.kind][w][0], BuildingData.path_text(b.kind, w),
				"Tap again: there is no way back" if sure else BuildingData.cost_text(Config.path_cost) if why == "" else why],
				UiStyle.EMBER if sure else Color(0.95, 0.8, 0.55) if w == "a" else Color(0.8, 0.45, 0.4), 19, Vector2(0, 118), sure)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.disabled = why != ""
		btn.pressed.connect(func():
			if _way == b.kind + w:
				_way = ""
				fortress.construction.ascend(b, w)
				close()
			else:
				_way = b.kind + w
				_rebuild())
		_box.add_child(btn)


## Was der Ausbau bringt: neue Rolle, sonst mehr Plätze, sonst die Beschreibung der Stufe.
func _gain(nl: int) -> String:
	if b.staff.role_unlock_text(nl) != "":
		return b.staff.role_unlock_text(nl).strip_edges()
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
