## Speicherstand im Browser (Godot legt "user://" im Web im Speicher des Browsers ab).
## - Speichert automatisch alle Config.autosave_interval Sekunden und wenn der Browser-Tab verlassen wird.
## - Nicht während einer Belagerung, nicht während der Hüter tot ist und nicht nach Spielende.
## - Gespeichert wird, was man sich für "später weiterspielen" merken muss. Gegner nicht (die erscheinen neu).
## - Laden geschieht über das Startfenster (ui/continue_panel.gd): apply().
extends Node

const PATH := "user://mauer_spielstand.json"
const SmallTorch := preload("res://scripts/zones/small_torch.gd")
const FirePit := preload("res://scripts/zones/fire_pit.gd")
const VERSION := 2                  # 2 = v0.3 (Wahnsinn, Talismane, Bewohner mit Namen); 1 wird noch gelesen

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node
@export var beacon: Node3D

var play_time := 0.0               # Sekunden gespielte Zeit (nur für die Anzeige)
var enabled := false               # erst nach der Wahl im Startfenster speichern
var finished := false              # Spiel zu Ende (Sieg/Niederlage) -> nichts mehr speichern
var _timer := 0.0


var _old_armor_orders := 0       # Rüstungs-Bestellungen aus älteren Spielständen (werden zu Ausrüstung)

func _ready() -> void:
	add_to_group("save")
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not enabled or get_tree().paused:
		return
	play_time += delta
	_timer += delta
	if _timer >= Config.autosave_interval:
		_timer = 0.0
		save()


## Browser-Tab wird verlassen / App in den Hintergrund -> schnell noch speichern.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_PAUSED:
		if enabled and not get_tree().paused:
			save()


func can_save() -> bool:
	return enabled and not finished and player.is_alive() and not siege.active \
			and fortress.is_fire_burning()


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(PATH)


## Spiel ist vorbei (Sieg/Niederlage): Stand löschen, nicht mehr speichern.
func game_finished() -> void:
	finished = true
	delete_save()


# --- Speichern -------------------------------------------------------------------

func save() -> void:
	if not can_save():
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("Speichern fehlgeschlagen (%d)" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(_collect()))
	f.close()
	get_tree().call_group("hud", "saved_flash")


func _collect() -> Dictionary:
	var bar: Node = player.skill_bar
	var p := player.global_position
	if player.on_tower:
		p = player.on_tower.work_spot()
	var d := {
		"version": VERSION,
		"time": play_time,
		"player": {
			"pos": [p.x, p.z], "health": player.health, "potions": player.potions,
			"flasks": player.flasks.duplicate(), "potion_sel": player.potion_sel,
			"xp": player.xp, "level": player.level, "carry": player.carry,
			"fuel": player.lantern.fuel,
			"slots": Array(bar.slots), "stash": Array(bar.stash), "levels": bar.levels,
			"branches": bar.branches, "madness": player.madness.value, "bar_on": bar.active,
			"talismans": Array(player.talismans), "equipped": Array(player.equipped),
			"talent_points": player.talent_points, "talents": player.talents, "gear": player.gear.keys(),
			"bonus": [player.bonus_hp, player.bonus_wick, player.bonus_potions],
			"runes": player.runes.duplicate(), "sockets": player.sockets.duplicate(true), "words": player.words.duplicate(),
		},
		"fort": {
			"stock": fortress.stock.duplicate(), "tool_wear": fortress.tool_wear,
			"bows": fortress.bows_total(), "armed": fortress.armed_target,
			"burn": fortress._burn_acc, "eat": fortress._eat_acc, "starve": fortress._starve_acc,
			"survivor": fortress._survivor_acc, "troops": fortress.troops_arrived, "unlocked": fortress.unlocked.keys(), "seen_goods": fortress.seen_goods.keys(), "herd": fortress.herd, "sheep_came": fortress.sheep_came,
			"feast": [fortress.feast_planned, fortress.feast_t, fortress.feast_cool, fortress.feasts_held], "focus": fortress.focus.duplicate(), "minimum": fortress.minimum.duplicate(), "gear_orders": fortress.gear_orders.duplicate(true), "watch_orders": fortress.watch_orders.duplicate(), "zone_jobs": fortress.zone_jobs,
			"residents": fortress.residents.map(func(r): return r.identity()),
			"graves": fortress.graves, "burials": fortress.burials, "away": fortress.away, "ration": fortress.ration_t, "tools": fortress.tools,
			"day": fortress.day, "day_time": fortress.day_time,
			"huts": fortress.huts.map(func(h): return h.built),
			"hut_gardens": fortress.huts.map(func(h): return [h.garden, h.veg]),
			"buildings": [],
			"paths": fortress.paths.save_data(),   # Wege + Trampelpfade (17. Chat)
			"paths_out": fortress.paths_out.save_data(),   # 23. Chat: Wege vor der Mauer
			# Pfeile (neunter Chat): liegen gebliebene Pfeile; "arrows" = Stand kennt schon Pfeile
			"arrows": 1,
			"gear_drops": get_tree().get_nodes_in_group("gear_drops").filter(func(p): return not p.is_queued_for_deletion() and p.good() != "").map(
					func(p): return [p.global_position.x, p.global_position.z, p.good()]),
			"arrow_piles": get_tree().get_nodes_in_group("arrow_piles").filter(func(p): return not p.is_queued_for_deletion()).map(
					func(p): return [p.global_position.x, p.global_position.z, p.output.get("pfeile", 0.0)]),
		},
		"shrines": get_tree().get_nodes_in_group("shrines").map(func(sh): return sh.opened),
		"rune_stones": get_tree().get_nodes_in_group("rune_stones").map(func(st): return st.ready_day),
		"rune_pickups": get_tree().get_nodes_in_group("rune_pickups").filter(func(rp): return not rp.is_queued_for_deletion()).map(
				func(rp): return [rp.rune_id, rp.global_position.x, rp.global_position.z]),
		"depots": get_tree().get_nodes_in_group("depots").filter(func(dp): return dp.zone_id != "").map(
				func(dp): return [dp.zone_id, dp.stock]),
		"event_t": get_tree().get_first_node_in_group("events").time_left,
		"torches": {},
		"beacon": beacon.lit,
		"forest": get_tree().get_first_node_in_group("forest").save_data(),
		"food_spots": get_tree().get_nodes_in_group("resources").map(func(r): return [r.amount, r._regrow]),
		"rocks": get_tree().get_nodes_in_group("rocks").map(func(r): return [r.amount, r._regrow]),
		"fire_pits": get_tree().get_nodes_in_group("fire_pits").map(
				func(t): return [t.global_position.x, t.global_position.z, t.fuel, t.depot.stock]),
		"small_torches": get_tree().get_nodes_in_group("small_torches").map(
				func(t): return [t.global_position.x, t.global_position.z, t.fuel]),
		"siege": {"count": siege.count, "last_night": siege.last_night, "gate_level": siege.gate.level,
				"wallwalk": fortress.wallwalk},
		"boss_defeated": get_parent().boss_defeated,
	}
	# Gebäude und Baustellen (Etappe 4: frei gesetzt, deshalb mit Art und Lage)
	for b in fortress.buildings:
		d["fort"]["buildings"].append({"kind": b.kind, "x": b.position.x, "z": b.position.z, "level": b.level,
				"wanted": b.wanted, "output": b.output.duplicate(), "input": b.input.duplicate(),
				"progress": b.progress, "ruin": b.ruin_id, "v": 2})
		if b.has_cells():
			var e: Dictionary = d["fort"]["buildings"].back()
			e["cells"] = [b.cells.x, b.cells.y]
			e["cell_state"] = b.cell_state.duplicate()
			e["cell_t"] = b.cell_t.duplicate()
			e["cell_mist"] = b.cell_mist.duplicate()
		if b.is_trap(b.kind):
			d["fort"]["buildings"].back()["trap"] = b.trap_charges
	# Was Träger gerade in Händen halten, kommt beim Speichern ins Lager (Aufträge werden nicht gespeichert)
	for r in fortress.residents:
		var c: Dictionary = r.carried()
		if not c.is_empty():
			d["fort"]["stock"][c["good"]] = d["fort"]["stock"].get(c["good"], 0.0) + c["n"]
	for t in get_tree().get_nodes_in_group("torches"):
		d["torches"][t.zone_id] = [t.built, t.fuel, t.lantern, t.lantern_wanted]
	return d


# --- Laden -----------------------------------------------------------------------

## Gespeicherte Daten lesen (oder {} wenn keine/kaputt).
func read() -> Dictionary:
	if not has_save():
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY or not int(d.get("version", 0)) in [1, VERSION]:
		return {}
	return d


## Kurzbeschreibung für das Startfenster.
func summary(d: Dictionary) -> String:
	var t := int(d.get("time", 0.0))
	var pl: Dictionary = d.get("player", {})
	var fo: Dictionary = d.get("fort", {})
	return "Spielzeit %d:%02d · Helden-Stufe %d · %d Bewohner · %d Holz" % [t / 60, t % 60,
			int(pl.get("level", 1)), fo.get("residents", []).size(), int(fo.get("stock", {}).get("holz", fo.get("wood", 0)))]


## Den gespeicherten Stand ins laufende Spiel übernehmen.
func apply(d: Dictionary) -> void:
	play_time = float(d.get("time", 0.0))
	_apply_world(d)
	_apply_fortress(d.get("fort", {}))
	_apply_player(d.get("player", {}))
	var s: Dictionary = d.get("siege", {})
	siege.count = int(s.get("count", 0))
	siege.last_night = int(s.get("last_night", 0))
	siege.gate.set_level(int(s.get("gate_level", 1)))   # Etappe 10: Tor ausgebaut
	fortress.set_wallwalk(bool(s.get("wallwalk", false)))   # 22. Chat: Wehrgang
	var ev := get_tree().get_first_node_in_group("events")
	if ev and d.has("event_t"):
		ev.time_left = float(d["event_t"])
	if d.get("boss_defeated", false):
		get_parent().boss_defeated = true
		for b in get_tree().get_nodes_in_group("boss"):
			b.queue_free()


func _apply_world(d: Dictionary) -> void:
	if d.get("beacon", false) and not beacon.lit:
		beacon._light_up(true)
	var torches: Dictionary = d.get("torches", {})
	for t in get_tree().get_nodes_in_group("torches"):
		if torches.has(t.zone_id):
			t.built = bool(torches[t.zone_id][0])
			t.fuel = float(torches[t.zone_id][1])
			var td: Array = torches[t.zone_id]
			t.lantern_wanted = td.size() > 3 and bool(td[3])
			if td.size() > 2 and bool(td[2]):
				t.make_lantern(true)
			t._update_visuals()
	get_tree().get_first_node_in_group("forest").load_data(d.get("forest", {}))
	var rocks: Array = d.get("rocks", [])
	var rock_nodes := get_tree().get_nodes_in_group("rocks")
	if rocks.size() <= rock_nodes.size():   # 21. Chat: neue Felsen hängen hinten an (größere Karte)
		for i in rocks.size():
			rock_nodes[i].amount = int(rocks[i][0])
			rock_nodes[i]._regrow = float(rocks[i][1])
			rock_nodes[i]._update()
	var world := get_tree().get_first_node_in_group("world")
	for e in d.get("fire_pits", []):
		var pit := Node3D.new()
		pit.set_script(FirePit)
		world.add_child(pit)
		pit.global_position = Vector3(float(e[0]), 0, float(e[1]))
		pit.built = true
		pit.fuel = float(e[2])
		pit._update_visuals()
		if e.size() > 3:
			for k in pit.depot.stock:
				pit.depot.stock[k] = int(e[3].get(k, 0))
			pit.depot.update_visuals()
	for e in d.get("small_torches", []):
		var t := Node3D.new()
		t.set_script(SmallTorch)
		world.add_child(t)
		t.global_position = Vector3(float(e[0]), 0, float(e[1]))
		t.built = true
		t.fuel = float(e[2])
		t._update_visuals()
	var stones: Array = d.get("rune_stones", [])
	var stone_nodes := get_tree().get_nodes_in_group("rune_stones")
	if stones.size() <= stone_nodes.size():
		for i in stones.size():
			stone_nodes[i].ready_day = int(stones[i])
	for rp in get_tree().get_nodes_in_group("rune_pickups"):
		rp.queue_free()
	for e in d.get("rune_pickups", []):
		if e is Array and e.size() >= 3 and RuneData.DEFS.has(str(e[0])):
			RuneDrops.spawn_pickup(get_tree().current_scene, str(e[0]), Vector3(float(e[1]), 0, float(e[2])))
	var shrines: Array = d.get("shrines", [])
	var shrine_nodes := get_tree().get_nodes_in_group("shrines")
	if shrines.size() <= shrine_nodes.size():
		for i in shrines.size():
			shrine_nodes[i].set_opened(bool(shrines[i]))
	for e in d.get("depots", []):
		for dp in get_tree().get_nodes_in_group("depots"):
			if dp.zone_id != "" and dp.zone_id == str(e[0]):
				for k in dp.stock:
					dp.stock[k] = int(e[1].get(k, 0))
				dp.update_visuals()
	var spots: Array = d.get("food_spots", [])
	var nodes := get_tree().get_nodes_in_group("resources")
	if spots.size() <= nodes.size():
		for i in spots.size():
			nodes[i].amount = int(spots[i][0])
			nodes[i]._regrow = float(spots[i][1])
			nodes[i]._update()


func _apply_fortress(f: Dictionary) -> void:
	if f.has("stock"):
		var st := {}
		var saved: Dictionary = f["stock"]
		for k in saved:
			st[str(k)] = float(saved[k])
		fortress.stock = st
	else:   # alter Stand (vor Etappe 2): nur Holz, Nahrung, Stein
		fortress.stock = {}
		fortress.wood = float(f.get("wood", 0.0))
		fortress.food = float(f.get("food", 0.0))
		fortress.stone = float(f.get("stone", 0.0))
	fortress.tool_wear = float(f.get("tool_wear", 0.0))
	fortress.bows = int(f.get("bows", 0))
	fortress._burn_acc = float(f.get("burn", 0.0))
	fortress._eat_acc = float(f.get("eat", 0.0))
	fortress._starve_acc = float(f.get("starve", 0.0))
	fortress._survivor_acc = float(f.get("survivor", 0.0))
	fortress.troops_arrived = int(f.get("troops", fortress.TROOPS.size()))   # ältere Stände: alle Trupps sind schon da
	fortress.unlocked.clear()
	for k in f.get("unlocked", []):
		fortress.unlocked[str(k)] = true
	fortress.seen_goods.clear()
	for k in f.get("seen_goods", []):
		fortress.seen_goods[str(k)] = true
	fortress._unlock_init = false   # beim nächsten Prüfen still nachtragen (alte Spielstände: alles, was schon steht)
	# Tiere (Etappe 7): ältere Stände bekommen die Tiere der Trupps, die schon angekommen sind
	fortress.herd = {}
	if f.has("herd"):
		for k in f["herd"]:
			fortress.herd[str(k)] = int(f["herd"][k])
	else:
		for i in range(1, mini(fortress.troops_arrived, fortress.TROOPS.size())):
			var an: Dictionary = fortress.TROOPS[i].get("animals", {})
			for k in an:
				fortress.herd[k] = fortress.herd.get(k, 0) + int(an[k])
		if fortress.troops_arrived >= fortress.TROOPS.size() and fortress.amount("pflug") < 1.0:
			fortress.add_good("pflug", 1.0)
	fortress.sheep_came = bool(f.get("sheep_came", false))
	var fe: Array = f.get("feast", [false, 0.0, 0.0, 0])   # Stufe 8: Dorffest
	fortress.feast_planned = bool(fe[0])
	fortress.feast_t = float(fe[1])
	fortress.feast_cool = float(fe[2])
	fortress.feasts_held = int(fe[3])
	# Fokus-Matrix und Mindestwerte; ältere Stände hatten einen Vorrang-Knopf -> diese Achse ganz nach außen
	var fo: Dictionary = f.get("focus", {})
	fortress.reset_focus()
	for k in fo:
		if fortress.focus.has(k):
			fortress.focus[k] = clampf(float(fo[k]), 0.0, 1.0)
	var old_p := str(f.get("priority", ""))
	if fo.is_empty() and fortress.focus.has(old_p):
		fortress.focus[old_p] = 1.0
	var mi: Dictionary = f.get("minimum", {})
	for k in mi:
		if fortress.minimum.has(k):
			fortress.minimum[k] = maxi(int(mi[k]), 0)
	fortress.gear_orders = []
	for o in f.get("gear_orders", []):
		if o is Dictionary and GearData.DEFS.has(str(o.get("slot", ""))):
			var go := {"slot": str(o["slot"]), "made": bool(o.get("made", false))}
			if o.has("word") and RuneData.WORDS.has(str(o["word"])):
				go["word"] = str(o["word"])
			fortress.gear_orders.append(go)
	_old_armor_orders = int(f.get("armor_orders", 0))   # Stand vor den Ausrüstungsplätzen (achter Chat)
	_apply_buildings(f.get("buildings", []))
	fortress.paths.load_data(f.get("paths", {}))
	fortress.paths_out.load_data(f.get("paths_out", {}))
	fortress.house_animals()
	# Bewohner: v2 mit Name/Eigenschaften/Stimmung, v1 nur mit Leben
	var list: Array = f.get("residents", [])
	var with_identity := not list.is_empty() and typeof(list[0]) == TYPE_DICTIONARY
	if with_identity:
		for r in fortress.residents:
			r.queue_free()
		fortress.residents.clear()
		for e in list:
			var a := randf() * TAU
			fortress._add_resident(Vector3(cos(a), 0, sin(a)) * 3.5, e)
	else:
		while fortress.residents.size() > list.size():
			var r: Node3D = fortress.residents.pop_back()
			r.queue_free()
		while fortress.residents.size() < list.size():
			var a := randf() * TAU
			fortress._add_resident(Vector3(cos(a), 0, sin(a)) * 3.5)
		for i in list.size():
			fortress.residents[i].hp = float(list[i])
	# Häuser (v0.4) und wer darin wohnt
	fortress.day = int(f.get("day", 1))
	fortress.day_time = float(f.get("day_time", 0.0))
	fortress._last_phase = fortress.phase()
	var hb: Array = f.get("huts", [])
	for i in mini(hb.size(), fortress.huts.size()):
		if bool(hb[i]):
			fortress.huts[i].built = true
			fortress.huts[i]._build_visual()
	var hg: Array = f.get("hut_gardens", [])
	for i in mini(hg.size(), fortress.huts.size()):
		if bool(hg[i][0]) and fortress.huts[i].built:
			fortress.huts[i].veg = float(hg[i][1])
			fortress.huts[i].make_garden()
	if with_identity:
		for h in fortress.huts:
			h.residents.clear()
		for i in mini(list.size(), fortress.residents.size()):
			var hi := int(list[i].get("house", -1))
			if hi >= 0 and hi < fortress.huts.size():
				fortress.residents[i].house = fortress.huts[hi]
				fortress.huts[hi].move_in(fortress.residents[i])
		for h in fortress.huts:
			h.update_label()
	fortress.graves = f.get("graves", [])
	fortress.burials = f.get("burials", [])
	fortress.update_graves()
	fortress.away = f.get("away", [])
	fortress.ration_t = float(f.get("ration", 0.0))
	var tl: Dictionary = f.get("tools", {})
	for k in fortress.tools:
		fortress.tools[k] = int(tl.get(k, 0))
	fortress.zone_jobs.clear()
	var jobs: Dictionary = f.get("zone_jobs", {})
	for k in jobs:
		fortress.zone_jobs[k] = int(jobs[k])
	# Pfeile (neunter Chat): liegen gebliebene wieder hinlegen; ältere Stände mit Wachturm bekommen einmalig welche
	for p in get_tree().get_nodes_in_group("arrow_piles"):
		p.queue_free()
	for p in get_tree().get_nodes_in_group("gear_drops"):
		p.queue_free()
	for e in f.get("gear_drops", []):
		if GearData.WATCH.has(str(e[2])):
			fortress.add_gear_drop(Vector3(float(e[0]), 0, float(e[1])), str(e[2]))
	fortress.watch_orders.clear()
	var wo: Dictionary = f.get("watch_orders", {})
	for k in wo:
		fortress.watch_orders[str(k)] = int(wo[k])
	for e in f.get("arrow_piles", []):
		if float(e[2]) >= 1.0:
			fortress.add_arrow_pile(Vector3(float(e[0]), 0, float(e[1])), float(e[2]))
	if not f.has("arrows") and fortress.has_built("tower") and fortress.amount("pfeile") < Config.arrows_old_save:
		fortress.add_good("pfeile", Config.arrows_old_save - fortress.amount("pfeile"))
	fortress._assign_jobs()


## Alte Stände (bis Etappe 3): feste Gebäude, gespeichert nach Namen. Gebaute kommen an ihren alten Platz.
const OLD_BUILDINGS := {"Storehouse": ["storehouse", Vector3(-7, 0, 6)], "Scrapyard": ["scrapyard", Vector3(7, 0, 6)],
		"Mushroom": ["mushroom", Vector3(-7, 0, -5)], "Workshop": ["workshop", Vector3(0, 0, 8.5)],
		"Carts": ["carts", Vector3(7.5, 0, -0.5)], "Tavern": ["tavern", Vector3(-7.5, 0, 0.5)],
		"Tower": ["tower", Vector3(6, 0, -8)]}


func _apply_buildings(saved) -> void:
	var list := []
	if typeof(saved) == TYPE_DICTIONARY:
		for n in saved:
			var e = saved[n]
			var lvl := int(e[0]) if typeof(e) == TYPE_ARRAY else int(e)
			if lvl <= 0 or not OLD_BUILDINGS.has(n):
				continue
			var o: Array = OLD_BUILDINGS[n]
			list.append({"kind": o[0], "x": o[1].x, "z": o[1].z, "level": lvl,
					"wanted": e[1] if typeof(e) == TYPE_ARRAY else -1,
					"output": e[2] if typeof(e) == TYPE_ARRAY and e.size() >= 4 else {},
					"input": e[3] if typeof(e) == TYPE_ARRAY and e.size() >= 4 else {}})
	elif typeof(saved) == TYPE_ARRAY:
		list = saved
	for e in list:
		var c: Array = e.get("cells", [0, 0])
		if str(e.get("kind", "")) == "smithy":
			# 23. Chat: die Schmiede ist jetzt die Werkstatt ab Stufe 2 – alte Schmiede = Werkstatt Stufe 2 (bzw. 3)
			e = e.duplicate()
			e["kind"] = "workshop"
			if int(e.get("level", 0)) > 0:
				e["level"] = mini(int(e["level"]) + 1, 3)
			e["wanted"] = -1
		var b: Node3D = fortress.add_site(str(e["kind"]), Vector3(float(e["x"]), 0, float(e["z"])), str(e.get("ruin", "")),
				Vector2i(int(c[0]), int(c[1])))
		var lvl := int(e.get("level", 0))
		for i in lvl:
			b.improve()
		b.wanted = int(e.get("wanted", -1)) if int(e.get("wanted", -1)) >= 0 else b.capacity()
		if b.kind == "outpost" and int(e.get("v", 1)) < 2:
			b.wanted = b.capacity()   # 16. Chat: früher passte nur 1 Turmwache hinauf, jetzt 3 – alte Stände einmal auffüllen
		b.progress = float(e.get("progress", 0.0))
		if e.has("trap") and b.built:
			b.trap_charges = int(e["trap"])   # 18. Chat: Zustand der Falle
			b._show_trap()
		for k in e.get("output", {}):
			b.output[str(k)] = float(e["output"][k])
		for k in e.get("input", {}):
			b.input[str(k)] = float(e["input"][k])
		if b.built and b.ruin_id != "":
			fortress.remove_ruin(b.ruin_id)
		if b.has_cells():
			var st: Array = e.get("cell_state", [])
			var tt: Array = e.get("cell_t", [])
			var mm: Array = e.get("cell_mist", [])
			for i in mini(st.size(), b.cell_state.size()):
				b.cell_state[i] = int(st[i])
				b.cell_t[i] = float(tt[i]) if i < tt.size() else 0.0
				b.cell_mist[i] = int(mm[i]) if i < mm.size() else 0
			b.grow(0.0)
		b.update_label()


func _apply_player(p: Dictionary) -> void:
	var pos: Array = p.get("pos", [0.0, 2.5])
	player.global_position = Vector3(float(pos[0]), 0, float(pos[1]))
	player.health = float(p.get("health", player.health))
	player.potions = int(p.get("potions", player.potions))
	var fl: Dictionary = p.get("flasks", {})   # 22. Chat: Trank-Sorten
	for k in player.flasks:
		player.flasks[k] = int(fl.get(k, 0))
	player.potion_sel = str(p.get("potion_sel", "traenke"))
	if not player.potion_sel in player.POTION_KINDS:
		player.potion_sel = "traenke"
	player.xp = int(p.get("xp", 0))
	player.level = int(p.get("level", 1))
	# Talentbaum (2.12.): ältere Stände bekommen die Punkte ihrer bisherigen Stufen nachträglich
	player.talent_points = int(p.get("talent_points", player.level - 1))
	player.talents = {}
	var tl: Dictionary = p.get("talents", {})
	for k in tl:
		player.talents[str(k)] = int(tl[k])
	if not Config.potions_enabled and player.talents.has("trank"):
		# Tränke vorerst aus: Punkte in „Heilkunde“ gibt es zurück
		player.talent_points += int(player.talents["trank"])
		player.talents.erase("trank")
	player.gear = {}
	if p.has("gear"):
		for s in p["gear"]:
			if GearData.DEFS.has(str(s)):
				player.gear[str(s)] = true
	else:
		# ältere Stände: Helm, Kettenhemd, Schild -> Helm, Kettenhemd, Beinschienen (Plätze Kopf, Torso, Beine)
		var old := ["kopf", "torso", "beine"]
		var n := int(p.get("armor", 0))
		for i in mini(n, 3):
			player.gear[old[i]] = true
		for i in range(n, mini(n + _old_armor_orders, 3)):
			fortress.gear_orders.append({"slot": old[i], "made": i - n < int(fortress.amount("ruestung"))})
	# Runen (zehnter Chat)
	player.runes = {}
	var ru: Dictionary = p.get("runes", {})
	for k in ru:
		if RuneData.DEFS.has(str(k)) and int(ru[k]) > 0:
			player.runes[str(k)] = int(ru[k])
	player.sockets = {}
	var so: Dictionary = p.get("sockets", {})
	for k in so:
		if not RuneData.SOCKETS.has(str(k)):
			continue
		var arr := []
		for e in so[k]:
			if e is Dictionary and RuneData.DEFS.has(str(e.get("id", ""))) and arr.size() < RuneData.SOCKETS[str(k)]:
				arr.append({"id": str(e["id"]), "left": int(e.get("left", -1))})
		if not arr.is_empty():
			player.sockets[str(k)] = arr
	player.words = {}
	var wo: Dictionary = p.get("words", {})
	for k in wo:
		if RuneData.WORDS.has(str(wo[k])):
			player.words[str(k)] = str(wo[k])
	player._rune_dirty = true
	var bo: Array = p.get("bonus", [0.0, 0.0, 0])
	player.bonus_hp = float(bo[0])
	player.bonus_wick = float(bo[1])
	player.bonus_potions = int(bo[2])
	player.lantern.fuel = float(p.get("fuel", player.lantern.fuel))
	var carry: Dictionary = p.get("carry", {})
	player.carry = {"wood": int(carry.get("wood", 0)), "food": int(carry.get("food", 0)),
			"stone": int(carry.get("stone", 0))}
	var bar: Node = player.skill_bar
	bar.slots.assign(p.get("slots", bar.slots))
	bar.stash.assign(p.get("stash", []))
	bar.levels.clear()
	var lv: Dictionary = p.get("levels", {})
	for k in lv:
		bar.levels[k] = int(lv[k])
	bar.branches = p.get("branches", {})
	bar.active = true   # die Leiste ist immer an (Knopf „Leiste an/aus“ entfernt)
	player.madness.value = float(p.get("madness", 0.0))
	# die „Umgekehrte Sanduhr“ ist jetzt das „Pendel“
	player.talismans.assign(Array(p.get("talismans", [])).map(func(x): return "pendulum" if x == "hourglass" else x))
	player.equipped.assign(Array(p.get("equipped", [])).map(func(x): return "pendulum" if x == "hourglass" else x))
	bar.index = 0
	bar.progress = 0.0
	bar.pending_mods.clear()
	bar.reset_cycle()
