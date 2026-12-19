## Speicherstand im Browser (Godot legt "user://" im Web im Speicher des Browsers ab).
## - Speichert jeden Morgen, wenn die Belagerung vorbei ist (Wunsch Max, 44. Chat), und über den Knopf „Speichern“ (55. Chat).
## - Nicht während einer Belagerung, nicht während der Hüter tot ist und nicht nach Spielende.
## - Gespeichert wird, was man sich für "später weiterspielen" merken muss. Gegner nicht (die erscheinen neu).
## - Laden geschieht über das Startfenster (ui/main_menu.gd): apply().
extends Node

const PATH := "user://mauer_spielstand.json"
const FirePit := preload("res://scripts/zones/fire_pit.gd")
const VERSION := 2                  # 2 = v0.3 (Wahnsinn, Talismane, Bewohner mit Namen)
## Gestrichene Gebäudearten: 37. Chat Wehrgang, 39. Chat Wachturm im Dorf, Fischteich, Erzgrube (Max)
const GONE_KINDS := ["wallwork", "tower", "fishpond", "orepit", "palisade", "tavern", "scrapyard", "mushroom", "garden", "carts"]   # 55. Chat: Palisaden gestrichen
const LAYOUT := 35                  # 34. Chat: Dorf in Waben (35 = Feuer mit Festring) – ältere Stände passen nicht mehr (Neustart)
const ERBE_PATH := "user://aschen_erbe.json"   # 16.12.: Asche-Erbe, bleibt über die Läufe (wird nie gelöscht)
var old_layout := false             # read() hat einen Stand vor den Waben gefunden

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node

var play_time := 0.0               # Sekunden gespielte Zeit (nur für die Anzeige)
var enabled := false               # erst nach der Wahl im Startfenster speichern
var finished := false              # Spiel zu Ende (Sieg/Niederlage) -> nichts mehr speichern
var _morning := false              # Morgen-Speichern steht noch aus (z. B. Held gerade tot)



func _ready() -> void:
	add_to_group("save")
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not enabled or get_tree().paused:
		return
	play_time += delta
	if _morning and can_save():
		_morning = false
		save()
		get_tree().call_group("hud", "toast", "Game saved")


## Jeden Morgen (Beginn der Arbeitszeit, die Belagerung ist dann vorbei) speichern – sobald es geht – Wunsch Max, 44. Chat.
func morning_save() -> void:
	_morning = true


## Knopf „Speichern“ oben rechts (55. Chat, Wunsch Max) – sagt, warum es gerade nicht geht.
func manual_save() -> void:
	var why := ""
	if not enabled or finished:
		why = "Can't save right now"
	elif siege.active:
		why = "No saving during a siege"
	elif not player.is_alive():
		why = "Not until the hero lives again"
	elif not fortress.is_fire_burning():
		why = "Not until the campfire burns"
	if why == "":
		save()
		why = "Game saved"
	get_tree().call_group("hud", "toast", why)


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


## 16.12. Asche-Erbe: {"asche": Summe, "runs": Läufe, "best": meiste Nächte}.
static func erbe() -> Dictionary:
	if not FileAccess.file_exists(ERBE_PATH):
		return {"asche": 0, "runs": 0, "best": 0}
	var d = JSON.parse_string(FileAccess.get_file_as_string(ERBE_PATH))
	return d if d is Dictionary else {"asche": 0, "runs": 0, "best": 0}


## Laufende (auch Niederlage): Nächte, Sieg und die Asche im Lager werden gutgeschrieben. Gibt die Zeile für den
## Ende-Bildschirm zurück.
func credit_run(won: bool) -> String:
	var nights: int = Config.nights_to_win if won else maxi(fortress.day - 1, 0)
	var ash := int(fortress.amount("asche"))
	var base: int = nights * Config.erbe_per_night + (Config.erbe_win if won else 0) + ash
	var gain := roundi(base * Run.erbe_factor())
	var e := erbe()
	e["asche"] = int(e.get("asche", 0)) + gain
	e["runs"] = int(e.get("runs", 0)) + 1
	e["best"] = maxi(int(e.get("best", 0)), nights)
	# 19.12. Ahnengruft: neue Totenmaske; die getragene kehrt nur nach einem Sieg zurück (sonst zerfällt sie)
	var crypt: Array = e.get("crypt", [])
	if won and not Run.mask.is_empty():
		crypt.append(Run.mask)
	var m := Run.make_mask(won, nights)
	crypt.append(m)
	e["crypt"] = crypt.slice(maxi(crypt.size() - Config.crypt_size, 0))
	erbe_write(e)
	return "%s's death mask rests in the crypt%s:\n%s\n\n" % [Run.mask_title(m), " – until you slay the %s that bears it" %
			Run.FOES[m.get("bearer", "lost")].trim_suffix("s") if m.get("held", false) else "", Run.mask_text(m)] + "Legacy: +%d ash (%d nights × %d%s, %d from storage%s) – now %d" % [gain, nights, Config.erbe_per_night,
			" + %d victory" % Config.erbe_win if won else "", ash,
			", Ember %d: +%d %%" % [Run.glut, roundi(Config.glut_bonus * Run.glut * 100)] if Run.glut > 0 else "", e["asche"]]


static func erbe_write(e: Dictionary) -> void:
	var f := FileAccess.open(ERBE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(e))
		f.close()


# --- Speichern -------------------------------------------------------------------

func save() -> void:
	if not can_save():
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("Saving failed (%d)" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(_collect()))
	f.close()


func _collect() -> Dictionary:
	var bar: Node = player.skill_bar
	var p := player.global_position
	if player.on_tower:
		p = player.on_tower.work_spot()
	var d := {
		"version": VERSION,
		"layout": LAYOUT,
		"time": play_time,
		"player": {
			"pos": [p.x, p.z], "health": player.health,
			"xp": player.xp, "level": player.level, "carry": player.carry, "goods": player.goods,
			"fuel": player.lantern.fuel,
			"slots": Array(bar.slots), "stash": Array(bar.stash), "levels": bar.levels,
			"branches": bar.branches, "forms": bar.forms, "bought_forms": bar.bought_forms, "form_levels": bar.form_levels, "madness": player.madness.value, "bar_on": bar.active,
			"talismans": Array(player.talismans), "equipped": Array(player.equipped),
			"gear": player.gear.keys(),
			"bonus": [player.bonus_hp, player.bonus_wick],
			"runes": player.runes.duplicate(), "sockets": player.sockets.duplicate(true), "words": player.words.duplicate(),
		},
		"fort": {
			"stock": fortress.stock.duplicate(), "tool_wear": fortress.tool_wear,
			"bows": fortress.bows_total(), "armed": fortress.armed_target,
			"burn": fortress._burn_acc, "eat": fortress._eat_acc, "starve": fortress._starve_acc,
			"survivor": fortress._survivor_acc, "troops": fortress.troops_arrived, "unlocked": fortress.unlocked.keys(), "seen_goods": fortress.seen_goods.keys(), "herd": fortress.herd, "sheep_came": fortress.sheep_came,
			"feast": [fortress.feast_planned, fortress.feast_t, fortress.feast_cool, fortress.feasts_held], "focus": fortress.focus.duplicate(), "minimum": fortress.minimum.duplicate(), "gear_orders": fortress.gear_orders.duplicate(true), "watch_orders": fortress.watch_orders.duplicate(),
			"residents": fortress.residents.map(func(r): return r.identity()),
			"graves": fortress.graves, "burials": fortress.burials, "restless": fortress.restless, "away": fortress.away, "ration": fortress.ration_t, "tools": fortress.tools,
			"day": fortress.day, "day_time": fortress.day_time, "trader": fortress.trader.save_data(), "techs": fortress.techs.keys(), "porters": fortress.porters_wanted, "relics": fortress.relics.save_data(), "council": fortress.council.save_data(),
			"hut_gardens": fortress.huts.map(func(h): return [h.garden, h.veg]),   # Häuser entstehen mit den Wohnwaben
			"buildings": [],
			"paths": fortress.paths.save_data(),   # 34. Chat: Abnutzung im Dorf (Trampelpfade, Kies)
			"paths_out": fortress.paths_out.save_data(),   # 23. Chat: Wege vor der Mauer
			# Pfeile (neunter Chat): liegen gebliebene Pfeile
			"gear_drops": get_tree().get_nodes_in_group("gear_drops").filter(func(p): return not p.is_queued_for_deletion() and p.good() != "").map(
					func(p): return [p.global_position.x, p.global_position.z, p.good()]),
			"arrow_piles": get_tree().get_nodes_in_group("arrow_piles").filter(func(p): return not p.is_queued_for_deletion()).map(
					func(p): return [p.global_position.x, p.global_position.z, p.output.get("pfeile", 0.0)]),
		},
		"run": Run.save_data(),   # 16.12.: Herkunft, Glut-Grad, Flüche
		"event_t": get_tree().get_first_node_in_group("events").time_left,
		"torches": {},
		"forest": get_tree().get_first_node_in_group("forest").save_data(),
		"food_spots": get_tree().get_nodes_in_group("resources").map(func(r): return [r.amount, r._regrow]),
		"rocks": get_tree().get_nodes_in_group("rocks").map(func(r): return [r.amount, r._regrow]),
		"fire_pits": get_tree().get_nodes_in_group("fire_pits").map(
				func(t): return [t.global_position.x, t.global_position.z, t.fuel]),
		"siege": {"count": siege.count, "last_night": siege.last_night, "gate_level": siege.gate.level,
				"rain": siege.rain_day, "goal": Config.nights_to_win},
		"boss_defeated": get_parent().boss_defeated,
	}
	# Gebäude und Baustellen (Etappe 4: frei gesetzt, deshalb mit Art und Lage)
	for b in fortress.buildings:
		d["fort"]["buildings"].append({"kind": b.kind, "x": b.position.x, "z": b.position.z, "level": b.level,
				"wanted": b.wanted, "output": b.output.duplicate(), "input": b.input.duplicate(),
				"progress": b.progress, "limits": b.limits.duplicate(), "breed": b.breed, "keep": b.keep, "cart": b.cart, "fertilize": b.fertilize, "prayed": b.prayed_day,
				"night": b.night_work, "prio": b.priority})
		if b.is_field():
			var e: Dictionary = d["fort"]["buildings"].back()
			e["cell_state"] = b.cell_state.duplicate()
			e["cell_t"] = b.cell_t.duplicate()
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
	if typeof(d) != TYPE_DICTIONARY or int(d.get("version", 0)) != VERSION:
		return {}
	if int(d.get("layout", 0)) < LAYOUT:
		old_layout = true
		return {}
	return d


## Kurzbeschreibung für das Startfenster.
func summary(d: Dictionary) -> String:
	var t := int(d.get("time", 0.0))
	var pl: Dictionary = d.get("player", {})
	var fo: Dictionary = d.get("fort", {})
	var o: Dictionary = Run.ORIGINS.get(str(d.get("run", {}).get("origin", "")), {})
	return "%sDay %d · Playtime %d:%02d · Hero level %d · %d residents · %d wood" % [
			o["name"] + " · " if o.has("name") else "", int(fo.get("day", 1)), t / 60, t % 60,
			int(pl.get("level", 1)), fo.get("residents", []).size(), int(fo.get("stock", {}).get("holz", 0))]


## Den gespeicherten Stand ins laufende Spiel übernehmen.
func apply(d: Dictionary) -> void:
	play_time = float(d.get("time", 0.0))
	Run.load_data(d.get("run", {}))
	_apply_world(d)
	_apply_fortress(d.get("fort", {}))
	_apply_player(d.get("player", {}))
	var s: Dictionary = d.get("siege", {})
	siege.count = int(s.get("count", 0))
	siege.last_night = int(s.get("last_night", 0))
	siege.rain_day = int(s.get("rain", 0))
	Config.nights_to_win = int(s.get("goal", 50))   # 16.12.: Stände von vor dem 20-Nächte-Lauf spielen ihre 50 Nächte zu Ende
	siege.gate.set_level(int(s.get("gate_level", 1)))   # Etappe 10: Tor ausgebaut
	var ev := get_tree().get_first_node_in_group("events")
	if ev and d.has("event_t"):
		ev.time_left = float(d["event_t"])
	if d.get("boss_defeated", false):
		get_parent().boss_defeated = true
		for b in get_tree().get_nodes_in_group("boss"):
			b.queue_free()


func _apply_world(d: Dictionary) -> void:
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
		# Feuerstellen stehen in Waben – alte rasten in ihre Wabe ein; geht das nicht (zu nah), kommen Stein und
		# Holz zurück ins Lager
		var at: Vector3 = Hex.center(Vector3(float(e[0]), 0, float(e[1])))
		if fortress.pit_blocker(at) != "":
			fortress.add_good("stein", Config.firepit_stone_cost)
			fortress.add_good("holz", 1)
			continue
		var pit := Node3D.new()
		pit.set_script(FirePit)
		world.add_child(pit)
		pit.global_position = at
		pit.built = true
		pit.fuel = float(e[2])
		pit._update_visuals()
	var spots: Array = d.get("food_spots", [])
	var nodes := get_tree().get_nodes_in_group("resources")
	if spots.size() <= nodes.size():
		for i in spots.size():
			nodes[i].amount = int(spots[i][0])
			nodes[i]._regrow = float(spots[i][1])
			nodes[i]._update()


func _apply_fortress(f: Dictionary) -> void:
	var st := {}
	var saved: Dictionary = f.get("stock", {})
	for k in saved:
		st[str(k)] = float(saved[k])
	fortress.stock = st
	fortress.tool_wear = float(f.get("tool_wear", 0.0))
	fortress.bows = int(f.get("bows", 0))
	fortress._burn_acc = float(f.get("burn", 0.0))
	fortress._eat_acc = float(f.get("eat", 0.0))
	fortress._starve_acc = float(f.get("starve", 0.0))
	fortress._survivor_acc = float(f.get("survivor", 0.0))
	fortress.troops_arrived = int(f.get("troops", fortress.TROOPS.size()))
	fortress.unlocked.clear()
	for k in f.get("unlocked", []):
		fortress.unlocked[str(k)] = true
	fortress.seen_goods.clear()
	for k in f.get("seen_goods", []):
		fortress.seen_goods[str(k)] = true
	fortress._unlock_init = false   # beim nächsten Prüfen still nachtragen (alte Spielstände: alles, was schon steht)
	fortress.herd = {}
	for k in f.get("herd", {}):
		fortress.herd[str(k)] = int(f["herd"][k])
	fortress.sheep_came = bool(f.get("sheep_came", false))
	var fe: Array = f.get("feast", [false, 0.0, 0.0, 0])   # Stufe 8: Dorffest
	fortress.feast_planned = bool(fe[0])
	fortress.feast_t = float(fe[1])
	fortress.feast_cool = float(fe[2])
	fortress.feasts_held = int(fe[3])
	# Fokus-Matrix und Mindestwerte
	var fo: Dictionary = f.get("focus", {})
	fortress.reset_focus()
	for k in fo:
		if fortress.focus.has(k):
			fortress.focus[k] = clampf(float(fo[k]), 0.0, 1.0)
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
	_apply_buildings(f.get("buildings", []))
	get_tree().get_first_node_in_group("forest").clear_buildings()
	fortress.paths.load_data(f.get("paths", {}))
	fortress.paths_out.load_data(f.get("paths_out", {}))
	fortress.house_animals()
	# Bewohner mit Name, Eigenschaften, Stimmung
	var list: Array = f.get("residents", [])
	for r in fortress.residents:
		r.queue_free()
	fortress.residents.clear()
	for e in list:
		var a := randf() * TAU
		fortress._add_resident(fortress.FIRE_POS + Vector3(cos(a), 0, sin(a)) * 3.5, e)
	# Häuser (v0.4) und wer darin wohnt
	fortress.day = int(f.get("day", 1))
	fortress.trader.load_data(f.get("trader", []))
	fortress.relics.load_data(f.get("relics", []))
	fortress.techs.clear()
	for t in f.get("techs", []):
		if fortress.TECHS.has(str(t)):
			fortress.techs[str(t)] = true
	fortress.day_time = float(f.get("day_time", 0.0))
	fortress.porters_wanted = int(f.get("porters", 0))
	fortress.council.load_data(f.get("council", {}))
	fortress._last_phase = fortress.phase()
	var hg: Array = f.get("hut_gardens", [])
	for i in mini(hg.size(), fortress.huts.size()):
		if bool(hg[i][0]):
			fortress.huts[i].veg = float(hg[i][1])
			fortress.huts[i].make_garden()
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
	fortress.restless = f.get("restless", {})
	fortress.update_graves()
	fortress.away = f.get("away", [])
	fortress.ration_t = float(f.get("ration", 0.0))
	var tl: Dictionary = f.get("tools", {})
	for k in fortress.tools:
		fortress.tools[k] = int(tl.get(k, 0))
	# Pfeile (neunter Chat): liegen gebliebene wieder hinlegen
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
	fortress._assign_jobs()


func _apply_buildings(list: Array) -> void:
	for e in list:
		if str(e["kind"]) in GONE_KINDS:
			continue   # gestrichen (Baustelle oder Gebäude aus älteren Spielständen)
		var b: Node3D = fortress.add_site(str(e["kind"]), Vector3(float(e["x"]), 0, float(e["z"])))
		for i in mini(int(e.get("level", 0)), b.max_level()):
			b.improve()
		b.wanted = int(e.get("wanted", -1)) if int(e.get("wanted", -1)) >= 0 else b.capacity()
		b.progress = float(e.get("progress", 0.0))
		for k in e.get("limits", {}):
			b.limits[str(k)] = int(e["limits"][k])
		b.breed = bool(e.get("breed", true))
		b.keep = int(e.get("keep", 0))
		b.cart = bool(e.get("cart", false))
		b.fertilize = bool(e.get("fertilize", false))
		b.prayed_day = int(e.get("prayed", 0))
		b.night_work = bool(e.get("night", false))
		b.priority = bool(e.get("prio", false))
		for k in e.get("output", {}):
			b.output[str(k)] = float(e["output"][k])
		for k in e.get("input", {}):
			b.input[str(k)] = float(e["input"][k])
		if b.is_field():
			var st: Array = e.get("cell_state", [])
			var tt: Array = e.get("cell_t", [])
			for i in mini(st.size(), b.cell_state.size()):
				b.cell_state[i] = int(st[i])
				b.cell_t[i] = float(tt[i]) if i < tt.size() else 0.0
			b.grow(0.0)
		b.update_label()


func _apply_player(p: Dictionary) -> void:
	var pos: Array = p.get("pos", [0.0, 7.6])
	player.global_position = Vector3(float(pos[0]), 0, float(pos[1]))
	player.health = float(p.get("health", player.health))
	player.xp = int(p.get("xp", 0))
	player.level = int(p.get("level", 1))
	player.gear = {}
	for s in p.get("gear", []):
		if GearData.DEFS.has(str(s)):
			player.gear[str(s)] = true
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
	player.lantern.fuel = float(p.get("fuel", player.lantern.fuel))
	var carry: Dictionary = p.get("carry", {})
	player.carry = {"wood": int(carry.get("wood", 0)), "food": int(carry.get("food", 0)),
			"stone": int(carry.get("stone", 0))}
	player.goods.clear()
	for g in p.get("goods", {}):
		player.goods[str(g)] = int(p["goods"][g])
	var bar: Node = player.skill_bar
	bar.slots.assign(p.get("slots", bar.slots))
	bar.stash.assign(p.get("stash", []))
	bar.levels.clear()
	var lv: Dictionary = p.get("levels", {})
	for k in lv:
		bar.levels[k] = int(lv[k])
	bar.branches = p.get("branches", {})
	bar.forms = p.get("forms", {})
	bar.bought_forms = p.get("bought_forms", [])
	bar.form_levels = p.get("form_levels", {})
	for f in p.get("boosted_forms", []):   # bis 16.12.: verstärkt = jetzt Stufe II
		bar.form_levels[f] = maxi(bar.form_levels.get(f, 1), 2)
	bar.active = true   # die Leiste ist immer an (Knopf „Leiste an/aus“ entfernt)
	player.madness.value = float(p.get("madness", 0.0))
	# die „Umgekehrte Sanduhr“ ist jetzt das „Pendel“
	player.talismans.assign(Array(p.get("talismans", [])).map(func(x): return "pendulum" if x == "hourglass" else x))
	player.equipped.assign(Array(p.get("equipped", [])).map(func(x): return "pendulum" if x == "hourglass" else x))
	bar.index = 0
	bar.progress = 0.0
	bar.pending_mods.clear()
	bar.reset_cycle()
