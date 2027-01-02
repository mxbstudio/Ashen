## Gebäude-Menü vor Ort (57. Chat, Wunsch Max): steht der Held vor einem Gebäude, öffnet der Knopf „… öffnen“ (Taste E)
## dieses Menü (mit Knopf „Abholen“: wartende Ware in die Trage des Helden). Es schiebt sich von unten hoch, die Kamera rückt das Gebäude in die freie obere Hälfte. Inhalt je Art:
## Arbeiter (Plätze mit Rolle und Name, − / +), Grenze („Fällen bis 80 Holz“), Werkstatt: Aufträge, Vorrat halten,
## Werkzeug-Stufen · Ställe: Tiere, Junge, Halten bis, Schlachten, Tiere suchen · Kräutergarten: zum Obstgarten umbauen ·
## Festplatz: Dorffest · Wohnhäuser:
## wer hier wohnt · Friedhof: Gräber. Ganz unten: Schließen und Verbessern. Das Spiel pausiert solange.
## 30.12. (Max: „unübersichtlich“): Reiter statt einer langen Liste (_page: Arbeit, Eigenes der Gebäudeart, Verbesserungen),
## Käufe alle als gleiche Zeile mit Preis in Symbolen (_buy), Erklärungen (_hint) nur mit eingeschaltetem „?“.
extends Control


var player: Node3D
var fortress: Node3D
var camera_rig: Node3D
var touch_controls: Control

var b: Node3D = null                # das offene Gebäude
var _sheet: Panel
var _main: VBoxContainer            # Kopf, Reiter, Seite, Fuß
var _pages: Control
var _box: VBoxContainer             # Seite, die gerade gefüllt wird
var _tab := 0
var _measure := 0                   # beim Öffnen liegen kurz alle Seiten aus, dann steht die Höhe des Blatts fest (Umbrüche)
var _need := 0.0                    # Höhe der längsten Seite
var _offers := 0                    # so viele Verbesserungen kann man sich gerade leisten
static var _help := false           # „?“: Erklärungen zeigen
const TOP := 0.36                   # so viel vom Bildschirm bleibt mindestens frei; das Blatt ist nur so hoch wie seine längste Seite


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
	_main = VBoxContainer.new()
	_main.set_anchors_preset(Control.PRESET_FULL_RECT)
	var r: Array = UiStyle.SHEET_RAND
	_main.offset_left = r[0] + 14
	_main.offset_right = -r[2] - 14
	_main.offset_top = r[1]
	_main.offset_bottom = -r[3] - 4
	_main.add_theme_constant_override("separation", 10)
	_sheet.add_child(_main)


func open(building: Node3D) -> void:
	b = building
	_tab = 0
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	_lay_out()


func _lay_out() -> void:
	_measure = 4
	_sheet.modulate.a = 0.0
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
	if _measure > 0:
		_measure -= 1
		_need = _pages.get_combined_minimum_size().y
		if _measure == 0:
			_sheet.modulate.a = 1.0
			_rebuild()
	var other: float = _main.get_combined_minimum_size().y - _main.offset_bottom + _main.offset_top
	var top := maxf(vp.y * TOP, vp.y - 8.0 - _need - other)
	_sheet.position = Vector2(col.position.x + 8.0, top)
	_sheet.size = Vector2(col.size.x - 16.0, vp.y - 8.0 - top)
	var cam: Camera3D = camera_rig.camera
	var want := Vector2(vp.x / 2.0, top * 0.55)
	var d := cam.unproject_position(b.global_position) - want
	var mpp: float = cam.size / (vp.x if cam.keep_aspect == Camera3D.KEEP_WIDTH else vp.y)   # Meter je Bildpunkt
	var move: Vector3 = camera_rig.screen_to_ground(Vector2(d.x, d.y / sin(deg_to_rad(35.264))).normalized()) \
			* Vector2(d.x * mpp, d.y * mpp / sin(deg_to_rad(35.264))).length()
	camera_rig.global_position += move * (1.0 - exp(-10.0 * delta))


func _rebuild() -> void:
	for c in _main.get_children():
		_main.remove_child(c)
		c.queue_free()
	_offers = 0
	_main.add_child(_header())
	var tabs := _row(8)
	_main.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_main.add_child(scroll)
	_pages = MarginContainer.new()
	_pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_pages)

	_page({"storehouse": "Goods", "altar": "Prayer"}.get(b.kind, "Work"))
	if b.description(b.level) != "":
		_hint(b.description(b.level))
	_waiting()
	match b.kind:
		"festground": _feast()
		"house": _dwellers()
		"cemetery": _graves()
		"altar": _pray()
		"storehouse": _store()
	if b.kind == "stall" and b.built:
		_choose_stall()
	_workers()
	_limit()
	_orders()
	_page("Forge" if b.has_forge() else "Bows")
	if b.kind == "workshop":
		_workshop()
	_page("Animals")
	if b.is_stall():
		_animals()
	_page("Relics")
	if b.kind == "altar":
		_relics()
	_page("Improve")
	if b.can_grow():
		_grow()
	if _path_open():
		_paths()
	if b.kind == "workshop":
		_tools()
	_techs()
	_cart()
	if b.is_stall():
		_mule()

	var full := _pages.get_children().filter(func(q): return q.get_child_count() > 0)
	_tab = clampi(_tab, 0, maxi(full.size() - 1, 0))
	tabs.visible = full.size() > 1
	for i in full.size():
		full[i].visible = i == _tab or _measure > 0
		var n := String(full[i].name)
		var btn := UiStyle.button(n + (" · %d" % _offers if n == "Improve" and _offers > 0 else ""), UiStyle.BONE, 21, Vector2(0, 58))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiStyle.dress(btn, UiStyle.BONE, i == _tab)
		btn.pressed.connect(func(): _tab = i; _rebuild())
		tabs.add_child(btn)
	_footer()
	UiStyle.pass_touch(_pages)


## Neue Seite; bleibt sie leer, bekommt sie keinen Reiter.
func _page(title: String) -> void:
	_box = VBoxContainer.new()
	_box.name = title
	_box.visible = false
	_box.add_theme_constant_override("separation", 12)
	_pages.add_child(_box)


func _header() -> Control:
	var head := _row(10)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", -4)
	names.add_child(_text(b.display_name(), 34, Color(1, 0.83, 0.48)))
	var state := _state()
	var size := "Level %d of %d" % [b.level, b.max_level()]
	for q in [[b.wings.size(), "wing"], [b.floor_sum(), "floor"]]:
		if q[0] > 0:
			size += " · %d %s%s" % [q[0], q[1], "s" if q[0] > 1 else ""]
	names.add_child(_text(size + (" · " + state[0] if state[0] != "" else ""), 19, state[1]))
	head.add_child(names)
	var help := UiStyle.icon_button("info")
	help.custom_minimum_size = Vector2(58, 58)
	help.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiStyle.dress(help, UiStyle.BONE, _help)
	help.pressed.connect(func(): _help = not _help; _lay_out())
	head.add_child(help)
	return head


## Zustand: arbeitet / ruht – Grund / baut gerade aus.
func _state() -> Array:
	if b._rise and b.grown() > 0:
		return ["growing", Color(1, 0.85, 0.5)]
	if b.busy():
		return ["being upgraded – %d %%" % roundi(b.site_fraction() * 100.0) if not b._rise else "being upgraded", Color(1, 0.85, 0.5)]
	if b.resting:
		return ["resting – %s" % b.rest_reason(), Color(1, 0.75, 0.5)]
	if b.needs_worker() and b.workers.is_empty():
		return ["nobody works here", Color(1, 0.6, 0.5)]
	if b.coal_short():
		return ["digging ore – no charcoal to smelt it", Color(1, 0.75, 0.5)]
	return ["working" if b.needs_worker() else "", Color(0.75, 0.78, 0.72)]


## Steht der Held da? Aus dem Dorfblick geöffnet geht nur, was seine Hände nicht braucht.
func _here() -> bool:
	return player.global_position.distance_to(b.global_position) < 8.0


# --- Abholen ---------------------------------------------------------------------------------------------------

## Was am Gebäude bereitliegt – Knopf „Abholen“ packt es in die Trage des Helden; am Feuer lädt er es ins
## Lager ab (Wunsch Max).
func _waiting() -> void:
	if not _here():
		return
	var parts := []
	for g in b.output:
		if b.output[g] >= 1.0:
			parts.append("%d %s" % [int(b.output[g]), Goods.name_of(g)])
	if parts.is_empty():
		return
	var room: int = player.capacity() - player.carry_total()
	var row := _row(8)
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
	_hint("The workers take it to storage once there's a full load (by the end of the workday at the latest). "
			+ "Pick up: the hero takes it along right away (unload at the fire or storehouse).")


## 16.12. (Max): Vorratslager – Trage abladen und Waren aus dem Lager holen.
func _store() -> void:
	if not _here():
		return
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
			btn.add_theme_constant_override("icon_max_width", 36)
		btn.pressed.connect(func():
			var n: int = fortress.take_out(g, player)
			if n > 0:
				get_tree().call_group("hud", "toast", "Carrying: %d %s" % [n, Goods.name_of(g)])
			_rebuild())
		grid.add_child(btn)
	_box.add_child(grid)


# --- Arbeiter ---------------------------------------------------------------------------------------------------

## Eine Zeile: wer hier arbeitet (Sonderrollen in Klammern), wie viele frei sind, − / +.
func _workers() -> void:
	if not b.needs_worker() or b.capacity(b.max_level()) <= 0:
		return
	var who := []
	for i in b.workers.size():
		if is_instance_valid(b.workers[i]):
			var r: Array = b.staff._role(i) if i >= b.staff._mains() else []
			who.append(b.workers[i].res_name + (" (%s)" % r[0] if not r.is_empty() else ""))
	var count: int = b.wanted_workers() if b.resting else b.workers.size()
	var free: int = fortress.labor.free_count()
	_stepper("Workers", "%s\n%d free in the village" % [", ".join(who) if not who.is_empty() else "nobody yet", free],
			"%d/%d" % [count, b.capacity()], count > 0, free > 0 and count < b.capacity(),
			func(s): fortress.labor.change_building_workers(b, s), "mensch")


# --- Grenze -----------------------------------------------------------------------------------------------------

func _limit() -> void:
	var g: String = b.limit_good()
	if g == "":
		return
	var lim: int = b.limits.get(g, 0)
	var step := 10 if g in ["holz", "stein", "getreide", "pilze"] else 5
	var have := int(fortress.amount(g))
	_stepper("%s limit" % Goods.name_of(g), "%d in storage" % have, str(lim) if lim > 0 else "off", lim > 0, true,
			func(s):
				var n: int = lim + s * step if lim > 0 else (ceili((have + 1.0) / step) * step if s > 0 else 0)
				if n <= 0:
					b.limits.erase(g)
				else:
					b.limits[g] = n
				b.update_need(fortress)
				fortress.labor._assign_jobs(), g)
	_hint("When this much is in storage, the building rests and its people help elsewhere. “off” = %s." % (
			"until there are %d" % Config.good_cap if g in Transport.WARES else "until storage is full"))


# --- Werkstatt / Schmiede ---------------------------------------------------------------------------------------

func _workshop() -> void:
	if b.has_forge() and not _here():
		_box.add_child(_text("Armor bench: come here to forge", 20, Color(1, 1, 1, 0.6)))
	elif b.has_forge():
		var bench := _offer("ruestung", "Armor bench", "Make your own armor by hand", {}, "", true)
		bench.pressed.connect(func():
			close()
			ArmorBench.open(self, player, fortress))
		_box.add_child(bench)
	if b.has_forge():
		var hero := []
		for o in fortress.crafting.gear_orders:
			if not o["made"]:
				hero.append(GearData.DEFS[o["slot"]]["name"])
		if not hero.is_empty():
			_box.add_child(_text("For the hero first: " + ", ".join(hero), 20, Color(1, 0.85, 0.5)))
		var posts: int = fortress.defense.guard_slots()
		_box.add_child(_section("Guards' gear"))
		_hint("Forged on its own, from left to right: spear, helm (+%d health), shield (−%d %% damage), jerkin (+%d health). Starts once %d tools are in storage." % [
				int(Config.watch_helm_hp), roundi(Config.watch_shield_block * 100), int(Config.watch_vest_hp), Config.smithy_spears_from_tools])
		var row := _row(6)
		for g in ["speere"] + GearData.WATCH.keys():
			var have: int = posts - fortress.defense.guards_need(g, b)
			var cell := _row(6)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_child(UiStyle.icon(g, 36))
			var n := _text("%d/%d" % [have, posts], 21, Color(0.62, 0.9, 0.62) if have >= posts else UiStyle.BONE)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.add_child(n)
			row.add_child(cell)
		_box.add_child(row)
	_box.add_child(_section("Keep in stock"))
	for g in ["pfeile", "werkzeug"] if b.has_forge() else ["pfeile"]:
		var v := int(b.target_of(g, fortress))
		var step := 10 if g == "pfeile" else 1
		_stepper(Goods.name_of(g), "%d in storage" % int(fortress.amount(g)), str(v), v > 0, true,
				func(s): b.limits[g] = maxi(v + s * step, 0), g)
	var row := _row(10)
	row.add_child(UiStyle.icon("boegen", 36))
	var l := _text("%d of %d residents carry a bow" % [fortress.defense.armed_count(), fortress.residents.size()], 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	_box.add_child(row)
	_hint("The workshop keeps making bows until everyone has one.")


## Laterne und Werkzeuge: schneller abbauen – höchstens bis zur Stufe der Werkstatt.
func _tools() -> void:
	var cr: Crafting = fortress.crafting
	if cr.lantern_grade <= Config.lantern_glass.size():
		_buy("laterne", "Lantern, grade %d" % (cr.lantern_grade + 1), "Holds off one more level of darkness in the crypt",
				cr.lantern_cost(), cr.grind_lantern)
		_hint("Black glass lies under the earth. The nearest way down is The Ossuary, north of the gate.")
	for kind in ["wood", "stone", "food"]:
		var lvl: int = cr.tools[kind]
		var title := "%s, level %d" % [Crafting.TOOL_NAMES[kind], lvl + 1]
		if lvl >= 3:
			_done("%s, level 3" % Crafting.TOOL_NAMES[kind])
		else:
			_buy({"wood": "holz", "stone": "stein", "food": "pilze"}[kind], title, "%s %d %% faster" % [Crafting.TOOL_VERBS[kind],
					roundi(Config.tool_speed_per_level * (lvl + 1) * 100)], {"holz": Config.tool_cost_wood[lvl], "stein": Config.tool_cost_stone[lvl]},
					func(): cr.upgrade_tool(kind), "" if b.level > lvl else "from level %d" % (lvl + 1))


# --- Ställe -----------------------------------------------------------------------------------------------------

## 16.12. (Max): leerer Stall – welche Tiere sollen hier wohnen? (gilt für immer)
func _choose_stall() -> void:
	_box.add_child(_section("Which animals?"))
	for k in BuildingData.STALLS.filter(func(x): return not fortress.construction.taken(x)):
		var room: int = {"henhouse": Config.stall_hens, "pigsty": Config.stall_pigs, "sheepfold": Config.stall_sheep,
				"cattle": Config.stall_cattle}[k]
		var gives := ", ".join(BuildingData.kind_outputs(k).map(func(g): return Goods.name_of(g)))
		var btn := UiStyle.button("%s – %d places: %s" % [BuildingData.NAMES[k], room, gives], Color(0.85, 0.75, 0.5), 21, Vector2(0, 64))
		btn.pressed.connect(func(): fortress.construction.choose_stall(b, k); _rebuild())
		_box.add_child(btn)
	_box.add_child(_text("The choice is permanent (each kind of stall stands only once).", 18, Color(1, 1, 1, 0.55)))


func _animals() -> void:
	var parts := []
	for sp in b.animals:
		parts.append("%d %s" % [b.animals[sp], fortress.livestock.animal_name(sp, b.animals[sp])])
	_box.add_child(_section("Animals %d of %d places" % [b.animal_count(), b.stall_room()]))
	_box.add_child(_text(", ".join(parts) if not parts.is_empty() else "no animals in the stall", 20,
			Color(1, 1, 1, 0.9) if not parts.is_empty() else Color(1, 0.7, 0.5)))
	_switches([["breed", "Breed", b.breed, func(): b.breed = not b.breed]])
	if b.kind != "henhouse":
		# 60. Chat: von „alle“ ließ sich nicht herunterschalten (Minus-Knopf gesperrt). Unterste Stufe = Zuchtbestand.
		var k: int = b.keep_room()
		var low: int = Config.butcher_keep * (2 if b.kind == "cattle" else 1)
		_stepper("Keep", "surplus is slaughtered", str(k) if b.keep > 0 else "all", k > low, b.keep > 0,
				func(s): b.keep = 0 if k + s >= b.stall_room() else maxi(k + s, low), "fleisch")
		for sp in b.animals:
			var can: bool = fortress.livestock.can_slaughter(sp)
			var btn := _offer("fleisch", "Slaughter one %s" % fortress.livestock.animal_name(sp), "+%d meat" % fortress.livestock.meat_of(sp), {},
					"" if can else "breeding pair stays")
			btn.disabled = not can
			btn.pressed.connect(func(): fortress.livestock.slaughter(sp); fortress.livestock.house_animals(); _rebuild())
			_box.add_child(btn)
	if Livestock.SEARCH_NAMES.has(b.kind):   # 57. Chat: ein Arbeiter zieht los und bringt Tiere mit
		var why: String = fortress.livestock.search_blocked(b.kind)
		var btn := _offer("map", "Search for %s" % Livestock.SEARCH_NAMES[b.kind], why if why != ""
				else "Finds a pair for sure, back %s" % ("tomorrow evening" if fortress.livestock.back_tomorrow() else "by dusk")
				if fortress.livestock.pairs_missing(b.kind) > 0
				else "%d %% chance, back by dusk" % roundi(fortress.livestock.search_chance() * 100), {})
		btn.disabled = why != ""
		btn.pressed.connect(func(): fortress.livestock.send_search(b.kind); _rebuild())
		_box.add_child(btn)
		_hint("A stall without a breeding pair sends someone on its own, and they always find one. After that: the earlier in the day, the better the chance. From 2 workers on, one searches on their own every morning.")


## Packtier (26.12.): eins für den Helden, ab Stall Stufe 2.
func _mule() -> void:
	var mule := fortress.mule as PackMule
	if is_instance_valid(mule) and mule.is_alive():
		_box.add_child(_text("✓ Pack mule – carries %d/%d" % [mule.total(), Config.mule_capacity], 19, DONE))
	elif b.level < 2:
		_box.add_child(_text("Pack mule – from level 2", 19, Color(1, 1, 1, 0.4)))
	else:
		_buy("pack", "Pack mule", "Follows you outside, carries %d and hears enemies in the dark" % Config.mule_capacity,
				Config.mule_cost, func():
					fortress.construction._pay(Config.mule_cost)
					fortress.add_mule(b.global_position + Vector3(0, 0, 3)))


## Holzaltar (18.12.): der Held betet einmal am Tag.
func _pray() -> void:
	if not b.built or not _here():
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


# --- Verbesserungen: Karren, Techniken (59. Chat, Vorbild Age of Empires 2) ---------------------------------------

## Jedes Gebäude mit Arbeitern bringt seine Waren selbst ins Lager – mit eigenem Karren tragen sie mehr.
func _cart() -> void:
	if not b.needs_worker():
		return
	if b.cart:
		_done("Cart")
	else:
		_buy("cart", "Cart", "Workers here carry %d× as much" % roundi(Config.cart_factor), {"holz": Config.cart_wood, "eisen": Config.cart_iron},
				func(): fortress.crafting.buy_cart(b))


const TECH_ICONS := {"double_axe": "holz", "heavy_plough": "getreide", "stonecraft": "stein", "wheelbarrow": "cart",
		"pack_frame": "pack", "fletching": "pfeile", "market": "storage"}

func _techs() -> void:
	for id in Crafting.TECHS:
		var t: Array = Crafting.TECHS[id]
		if t[1] != b.kind:
			continue
		if fortress.crafting.has_tech(id):
			_done(t[0])
		else:
			_buy(TECH_ICONS[id], t[0], t[4], t[3], func(): fortress.crafting.buy_tech(id, b), "" if b.level >= t[2] else "from level %d" % t[2])


# --- Nachtarbeit und Vorrang (18.12., Max: Wirtschaft effektiver) ------------------------------------------------

func _orders() -> void:
	if not b.needs_worker() or not b.built:
		return
	var list := [["priority", "Priority", b.priority, func(): b.priority = not b.priority; fortress.labor._assign_jobs()]]
	if not BuildingData.is_outwork(b.kind) and b.hut_kind() == "":   # draußen kommen nachts Gegner
		list.append(["night", "Night work", b.night_work, func(): b.night_work = not b.night_work])
	_switches(list)
	_hint("Priority: workers and materials come here first." + (" Night work: rested workers keep going (%d %% speed), mood drops." % roundi(
			Config.overtime_speed * 100) if list.size() > 1 else ""))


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
	for r in b.home.residents if b.home else []:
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

func _path_open() -> bool:
	return b.level == Building.MAX_LEVEL and b.can_improve() and BuildingData.PATHS.has(b.kind)


func _footer() -> void:
	var row := _row(10)
	_main.add_child(row)
	row.alignment = BoxContainer.ALIGNMENT_END
	if b.can_improve():
		row.add_child(_upgrade())
	elif b.can_grow() and (_measure > 0 or not _pages.get_child(-1).visible):   # führt zur Seite Improve
		var more := _offer("", "Enlarge", "Add a wing or another floor", {}, "", true)
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.pressed.connect(func(): _tab = 99; _rebuild())
		row.add_child(more)
	if fortress.construction.can_move(b):
		var mv := UiStyle.button("Move", UiStyle.BONE, 21, Vector2(96, 0))
		var it := b                # close() leert b
		mv.pressed.connect(func(): close(); get_node("../Build").move(it))
		row.add_child(mv)
	row.add_child(UiStyle.close_button(close, "Close" + UiStyle.key_hint("E")))


func _upgrade() -> Button:
	var nl: int = b.level + 1
	var up: Button
	if _path_open():
		up = _offer("", "Level 4", "Choose one of two paths" if BuildingData.PATHS[b.kind].size() > 1 else BuildingData.PATHS[b.kind]["a"][0], {}, "", true)
		up.pressed.connect(func(): _tab = 99; _rebuild())   # letzte Seite: Improve
	else:
		var cost: Dictionary = fortress.construction.improve_cost(b)
		var why: String = fortress.construction.improve_blocker(b)
		up = _offer("", _goal(nl), _gain(nl) if why == "" or why.begins_with("Missing") else why, cost, "", true)
		up.disabled = not fortress.construction.can_build(b)
		up.pressed.connect(func(): fortress.construction.build(b); _rebuild())
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return up


## Große Betriebe: ein Flügel in die Breite (Platz wählt man auf der Karte) oder ein Geschoss in die Höhe.
func _grow() -> void:
	_box.add_child(_section("Enlarge"))
	var it := b                    # close() leert b
	var c: Construction = fortress.construction
	for up in [false, true] if b.kind in BuildingData.LOW else [false]:
		var why := c.grow_blocker(b, up)
		var wait := why == "" or why.begins_with("Missing")
		_buy("floor" if up else "wing", "Another floor" if up else "New wing", (b.floor_text() if up else b.wing_text()) if wait else why,
				c.grow_cost(b, up) if wait else {}, (func(): c.add_floor(it)) if up else (func(): close(); get_node("../Build").grow(it)),
				"" if wait else "—")
	_hint("There is only one of each works, but it keeps growing: up to %d wings, and up to %d floors on top of every house that doesn't hide the fire." % [
			Config.max_wings, Config.max_floors])


## Vierte Stufe: zwei Wege, einer davon für den Rest des Laufs. Der erste Tipp wählt aus, erst der zweite baut.
var _way := ""

func _paths() -> void:
	_box.add_child(_section("Level 4: choose one path" if BuildingData.PATHS[b.kind].size() > 1 else "Level 4"))
	_box.add_child(_text("The choice is final. The boss of every %dth night carries an Ember Heart (you have %d)" % [Config.boss_night_every,
			int(fortress.amount("herz"))], 18, Color(1, 1, 1, 0.6)))
	var why: String = fortress.missing_text(Config.path_cost)
	for w: String in BuildingData.PATHS[b.kind]:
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
	return b.description(nl).get_slice(" – ", 0)


func _goal(nl: int) -> String:
	match b.kind:
		"kitchen": return "Tavern" if nl == 2 else "Level %d" % nl
		"workshop": return "Smithy" if nl == 2 else "Level %d" % nl
		"bakery": if nl == 2: return "Mill"
		"house": return "Upper floor" if nl == 2 else "Timber framing"
	return "Level %d" % nl


# --- Bausteine --------------------------------------------------------------------------------------------------

const DONE := Color(0.62, 0.9, 0.62, 0.8)


func _section(text: String) -> Label:
	return _text(text, 24, Color(1, 0.66, 0.38))


func _text(text: String, size := 20, c := Color(1, 1, 1, 0.9)) -> Label:
	var l := UiStyle.label(text, size, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return l


## Erklärung – nur mit eingeschaltetem „?“ im Kopf.
func _hint(text: String) -> void:
	if _help:
		_box.add_child(_text(text, 18, Color(1, 1, 1, 0.55)))


func _done(text: String) -> void:
	_box.add_child(_text("✓ " + text, 19, DONE))


func _row(gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return row


## Knopf „Symbol · Name und Wirkung · Preis“; was fehlt, steht rot. lock: Grund statt Preis („from level 2“).
func _offer(icon: String, title: String, effect: String, cost: Dictionary, lock := "", main := false) -> Button:
	var btn := UiStyle.button("", UiStyle.BONE, 20, Vector2(0, 92 if main else 78), main)
	var row := _row(12)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 16
	row.offset_right = -16
	btn.add_child(row)
	if icon != "":
		row.add_child(UiStyle.icon(icon, 40))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_theme_constant_override("separation", -4)
	mid.add_child(_text(title, 23 if main else 21, Color(1.0, 0.82, 0.62) if main else UiStyle.BONE))
	var e := _text(effect, 18, Color(1, 1, 1, 0.62))
	e.max_lines_visible = 2
	e.add_theme_constant_override("line_spacing", -5)
	mid.add_child(e)
	row.add_child(mid)
	if lock != "":
		row.add_child(_fixed(lock, 18, Color(1, 1, 1, 0.45)))
	else:
		var miss: Dictionary = fortress.cost_missing(cost)
		for g in cost:
			var c := _row(3)
			c.add_child(UiStyle.icon(g, 28))
			c.add_child(_fixed(str(cost[g]), 21, Color(1.0, 0.45, 0.38) if miss.has(g) else UiStyle.BONE))
			row.add_child(c)
	return btn


func _fixed(text: String, size: int, c: Color) -> Label:
	var l := _text(text, size, c)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


func _buy(icon: String, title: String, effect: String, cost: Dictionary, f: Callable, lock := "") -> void:
	var btn := _offer(icon, title, effect, cost, lock)
	btn.disabled = lock != "" or not fortress.cost_missing(cost).is_empty()
	if btn.disabled:
		btn.get_child(0).modulate.a = 0.6
	else:
		_offers += 1
	btn.pressed.connect(func(): f.call(); Sfx.play("pickup"); _rebuild())
	_box.add_child(btn)


## Zeile „Symbol · Name, darunter Zustand · [−] Wert [+]“; f bekommt −1 oder +1, danach wird neu aufgebaut.
func _stepper(title: String, sub: String, value: String, can_minus: bool, can_plus: bool, f: Callable, icon: String) -> void:
	var row := _row(8)
	row.add_child(UiStyle.icon(icon, 36))
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", -4)
	mid.add_child(_text(title, 21))
	mid.add_child(_text(sub, 18, Color(1, 1, 1, 0.6)))
	row.add_child(mid)
	for s in [-1, 1]:
		var btn := UiStyle.button("−" if s < 0 else "+", UiStyle.BONE, 30, Vector2(70, 62))
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.disabled = not (can_minus if s < 0 else can_plus)
		btn.pressed.connect(func(): f.call(s); _rebuild())
		row.add_child(btn)
		if s < 0:
			var v := UiStyle.label(value, 25, Color(1, 0.9, 0.6))
			v.custom_minimum_size = Vector2(66, 0)
			row.add_child(v)
	_box.add_child(row)


## Schalter nebeneinander, eingeschaltet glimmen sie: [Symbol, Name, an, Umschalten].
func _switches(list: Array) -> void:
	var row := _row(10)
	for d in list:
		var btn := UiStyle.button(d[1], UiStyle.BONE, 20, Vector2(0, 62))
		UiStyle.dress(btn, UiStyle.BONE, d[2])
		btn.icon = load("res://assets/ui/symbole/%s.svg" % d[0])
		btn.add_theme_constant_override("icon_max_width", 28)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_constant_override("h_separation", 12)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func(): d[3].call(); Sfx.play("pickup"); _rebuild())
		row.add_child(btn)
	_box.add_child(row)
