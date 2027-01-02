## Speicherstand im Browser (Godot legt "user://" im Web im Speicher des Browsers ab).
## - Speichert jeden Morgen, kurz vor jeder Belagerung, beim Wechsel ins Hauptmenü und über den Knopf „Save“.
## - Nicht während einer Belagerung, nicht während der Hüter tot ist und nicht nach Spielende.
## - Gespeichert wird, was man sich für "später weiterspielen" merken muss. Gegner nicht (die erscheinen neu).
## - Laden geschieht über das Startfenster (ui/main_menu.gd): apply().
extends Node

const PATH := "user://mauer_spielstand.json"
const VERSION := 2                  # 2 = v0.3 (Wahnsinn, Talismane, Bewohner mit Namen)
## Gestrichene Gebäudearten: 37. Chat Wehrgang, 39. Chat Wachturm im Dorf, Fischteich, Erzgrube (Max)
const GONE_KINDS := ["wallwork", "tower", "fishpond", "orepit", "palisade", "tavern", "scrapyard", "mushroom", "garden", "carts", "guardhouse", "smelter", "tannery", "brewery", "school"]   # 55. Chat: Palisaden; 19.12.: Wachstube, Schmelze/Gerberei/Brauerei (jetzt Ausbaustufen); 20.12. Kampfschule (Formen im Legacy)
const LAYOUT := 35                  # 34. Chat: Dorf in Waben (35 = Feuer mit Festring) – ältere Stände passen nicht mehr (Neustart)
const ERBE_PATH := "user://aschen_erbe.json"   # 16.12.: Asche-Erbe, bleibt über die Läufe (wird nie gelöscht)
var old_layout := false             # read() hat einen Stand vor den Waben gefunden

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node

var play_time := 0.0               # Sekunden gespielte Zeit (nur für die Anzeige)
var enabled := false               # erst nach der Wahl im Startfenster speichern
var finished := false              # Spiel zu Ende (Sieg/Niederlage) -> nichts mehr speichern
var _pending := false              # Speichern steht noch aus (z. B. Held gerade tot)



func _ready() -> void:
	add_to_group("save")
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not enabled or get_tree().paused:
		return
	play_time += delta
	if _pending and can_save():
		_pending = false
		save()
		get_tree().call_group("hud", "toast", "Game saved")


## Speichern, sobald es geht: jeden Morgen, wenn die Belagerung vorbei ist (Wunsch Max, 44. Chat), und bei der Warnung kurz
## vor der nächsten (23.12., Max) – wer mitten in der Belagerung aufhört, setzt dort wieder an.
func save_soon() -> void:
	_pending = true


## Knopf „Speichern“ oben rechts (55. Chat, Wunsch Max) – sagt, warum es gerade nicht geht.
func manual_save() -> void:
	var why := blocker()
	save()
	get_tree().call_group("hud", "toast", why if why != "" else "Game saved")


## Warum gerade nicht gespeichert werden kann ("" = geht).
func blocker() -> String:
	if not enabled or finished:
		return "Can't save right now"
	if FirstNight.on():
		return "Not before dawn"
	if siege.active:
		return "No saving during a siege"
	if Lights.below and not Gruft.resting():
		return "Below the earth, only at a rest fire"
	if not player.is_alive():
		return "Not until the hero lives again"
	return "" if fortress.is_fire_burning() else "Not until the campfire burns"


func can_save() -> bool:
	return blocker() == ""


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


## Laufende: Nächte, Avatar-Nächte und die Asche im Lager werden gutgeschrieben, die Chronik kommt zur neuen Maske. handed = das
## Feuer übergeben (31.12.), sonst ging es aus – dann ist die Hälfte der Asche verloren. Gibt die Chronik (Chronicle.page) mit
## "gain" = Asche fürs Erbe und "longest" = längster Lauf bisher zurück.
func credit_run(handed: bool) -> Dictionary:
	var nights: int = maxi(fortress.day - 1, 0)
	var won := handed and nights >= Config.avatar_every
	var storms: int = nights / Config.avatar_every * Config.erbe_win
	var ash := roundi(minf(fortress.amount("asche"), nights * Config.erbe_ash_per_night) * (1.0 if handed else 0.5))
	var base: int = nights * Config.erbe_per_night + storms + ash
	var gain := roundi(base * Run.erbe_factor())
	var e := erbe()
	e["asche"] = int(e.get("asche", 0)) + gain
	e["runs"] = int(e.get("runs", 0)) + 1
	var old := int(e.get("best", 0))
	e["best"] = maxi(int(e.get("best", 0)), nights)
	e["moment"] = Chronicle.book["best"].get("kind", "")
	# 19.12. Ahnengruft: neue Totenmaske; die getragene kehrt nur zurück, wenn der Avatar überstanden und das Feuer übergeben ist
	var crypt: Array = e.get("crypt", [])
	if won and not Run.mask.is_empty():
		crypt.append(Run.mask)
	var m := Run.make_mask(won, nights, not handed)
	crypt.append(m)
	e["crypt"] = crypt.slice(maxi(crypt.size() - Config.crypt_size, 0))
	var score := nights * (1.0 + Config.glut_bonus * Run.glut)
	var best := score >= float(e.get("keeper", {}).get("score", 0.0))
	if best:
		e["keeper"] = _keeper(score, m)
	erbe_write(e)
	var run := Chronicle.page(handed, nights, fortress.residents.map(func(r): return {"name": r.res_name, "traits": r.traits, "mind": r.mind.memories}), m)
	run["gain"] = gain
	run["longest"] = nights > old
	run["keeper"] = best
	Chronicle.keep(run, e["crypt"])
	return run


## 31.12.: Der beste Lauf bleibt im Erbe, mit Dorf und Kraft des Helden – daraus wird die Ruine mit seinem Hüter.
func _keeper(score: float, m: Dictionary) -> Dictionary:
	var d := _collect()
	var hero := {}
	for k in ["level", "slots", "levels", "branches", "forms", "run_forms", "armor", "gear", "runes", "talismans", "equipped"]:
		hero[k] = d["player"][k]
	return {"score": score, "mask": m, "gate": siege.gate.level, "hero": hero,
			"buildings": d["fort"]["buildings"].filter(func(b): return b["level"] > 0).map(func(b): return [b["kind"], b["x"], b["z"], b["level"], b["path"], b["fx"], b.get("floors", 0), b.get("wings", [])])}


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
	var d := {
		"version": VERSION,
		"layout": LAYOUT,
		"time": play_time,
		"player": {
			"pos": [0.0, 7.6] if Lights.below else [p.x, p.z], "health": player.health,
			"xp": player.xp, "level": player.level, "carry": player.carry, "goods": player.goods,
			"fuel": player.lantern.fuel,
			"slots": Array(bar.slots), "stash": Array(bar.stash), "levels": bar.levels,
			"branches": bar.branches, "forms": bar.forms, "run_forms": bar.run_forms, "madness": player.madness.value, "bar_on": bar.active,
			"talismans": Array(player.talismans), "equipped": Array(player.equipped),
			"gear": player.gear.keys(), "armor": player.armor,
			"bonus": [player.bonus_hp, player.bonus_wick],
			"runes": player.runes.save_data(), "builds": player.builds.save_data(),
		},
		"fort": {
			"stock": fortress.stock.duplicate(), "tool_wear": fortress.crafting.tool_wear,
			"bows": fortress.defense.bows_total(),
			"burn": fortress._burn_acc, "eat": fortress._eat_acc, "starve": fortress._starve_acc,
			"survivor": fortress._survivor_acc, "troops": fortress.growth.troops_arrived, "unlocked": fortress.growth.unlocked.keys(), "seen_goods": fortress.seen_goods.keys(), "herd": fortress.livestock.herd, "sheep_came": fortress.livestock.sheep_came,
			"feast": [fortress.life.feast_planned, fortress.life.feast_t, fortress.life.feast_cool, fortress.life.feasts_held], "gear_orders": fortress.crafting.gear_orders.duplicate(true), "armor_wish": fortress.crafting.wish,
			"residents": fortress.residents.map(func(r): return r.identity()),
			"graves": fortress.life.graves, "burials": fortress.life.burials, "restless": fortress.life.restless, "away": fortress.livestock.away, "tools": fortress.crafting.tools,
			"day": fortress.day, "day_time": fortress.day_time, "trader": fortress.trader.save_data(), "techs": fortress.crafting.techs.keys(), "lantern": fortress.crafting.lantern_grade, "porters": fortress.transport.porters_wanted, "mule": fortress.mule.save_data() if is_instance_valid(fortress.mule) else {}, "relics": fortress.relics.save_data(), "council": fortress.council.save_data(), "hearth": fortress.hearth.save_data(), "musings": fortress.musings.save_data(),
			"hut_gardens": fortress.huts.map(func(h): return [h.garden, h.veg]),   # je Wohnhaus
			"buildings": [],
			"paths": fortress.paths.save_data(),   # 34. Chat: Abnutzung im Dorf (Trampelpfade, Kies)
			"paths_out": fortress.paths_out.save_data(),   # 23. Chat: Wege vor der Mauer
			# Pfeile (neunter Chat): liegen gebliebene Pfeile
			"gear_drops": get_tree().get_nodes_in_group("gear_drops").filter(func(p): return not p.is_queued_for_deletion() and p.good() != "").map(
					func(p): return [p.global_position.x, p.global_position.z, p.good()]),
			"remains": get_tree().get_nodes_in_group("remains").filter(func(p): return not p.is_queued_for_deletion()).reduce(
					func(a, p): return a + p.save_data(), []),   # Bonereach: die Toten
			"arrow_piles": get_tree().get_nodes_in_group("arrow_piles").filter(func(p): return not p.is_queued_for_deletion()).map(
					func(p): return [p.global_position.x, p.global_position.z, p.output.get("pfeile", 0.0)]),
		},
		"run": Run.save_data(),   # 16.12.: Herkunft, Glut-Grad, Flüche
		"forest": get_tree().get_first_node_in_group("forest").save_data(),
		"gruft": get_tree().get_first_node_in_group("gruft").save_data(),
		"outland": get_tree().get_first_node_in_group("outland").save_data(),
		"siege": {"count": siege.count, "last_night": siege.last_night, "gate_level": siege.gate.level, "gate_low": siege.gate.low,
				"rain": siege.rain_day, "dread": siege.dread, "fire": fortress.fire.life},
		"boss_defeated": get_parent().boss_defeated,
	}
	# Gebäude und Baustellen (Etappe 4: frei gesetzt, deshalb mit Art und Lage)
	for b in fortress.buildings:
		d["fort"]["buildings"].append({"kind": b.kind, "x": b.position.x, "z": b.position.z, "level": b.level if b.path == "" else b.max_level(), "path": b.path, "fx": b.faces,
				"wanted": b.wanted, "output": b.output.duplicate(), "input": b.input.duplicate(),
				"progress": b.progress, "project": b.project.duplicate(), "limits": b.limits.duplicate(), "breed": b.breed, "keep": b.keep, "cart": b.cart, "prayed": b.prayed_day,
				"moved": b.level > 0 and not b.built, "night": b.night_work, "prio": b.priority})
		if not b.beds.is_empty():
			d["fort"]["buildings"].back()["beds"] = b.beds.map(func(x): return x.state())
		if b.grown() > 0:
			d["fort"]["buildings"].back().merge({"floors": b.floors, "wings": b.wings.map(func(w): return [w.position.x, w.position.z, w.faces, w.floors])})
		if b.is_field():
			var e: Dictionary = d["fort"]["buildings"].back()
			e["cell_state"] = b.farming.cell_state.duplicate()
			e["cell_t"] = b.farming.cell_t.duplicate()
	# Was Träger gerade in Händen halten, kommt beim Speichern ins Lager (Aufträge werden nicht gespeichert)
	for r in fortress.residents:
		var c: Dictionary = r.haul.carried()
		if not c.is_empty():
			d["fort"]["stock"][c["good"]] = d["fort"]["stock"].get(c["good"], 0.0) + c["n"]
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
	siege.dread = float(s.get("dread", 0.0))
	siege.fire.life = float(s.get("fire", 100.0))
	siege.gate.set_level(int(s.get("gate_level", 1)))   # Etappe 10: Tor ausgebaut
	siege.gate.low = float(s.get("gate_low", 1.0))
	if d.get("boss_defeated", false):
		get_parent().boss_defeated = true
		for b in get_tree().get_nodes_in_group("boss"):
			b.queue_free()


func _apply_world(d: Dictionary) -> void:
	get_tree().get_first_node_in_group("gruft").load_data(d.get("gruft", {}))
	var same: bool = int(d.get("run", {}).get("map", 0)) == Run.MAP_V   # sonst: Stand von vor der großen Karte
	get_tree().get_first_node_in_group("forest").load_data(d.get("forest", {}), same)
	if same:
		get_tree().get_first_node_in_group("outland").load_data(d.get("outland", {}))


func _apply_fortress(f: Dictionary) -> void:
	var st := {}
	var saved: Dictionary = f.get("stock", {})
	for k in saved:
		st[str(k)] = float(saved[k])
	st.get_or_add("talg", float(Config.tallow_start))   # Stände von vor der Laternenstraße
	fortress.stock = st
	fortress.crafting.tool_wear = float(f.get("tool_wear", 0.0))
	fortress.bows = int(f.get("bows", 0))
	fortress._burn_acc = float(f.get("burn", 0.0))
	fortress._eat_acc = float(f.get("eat", 0.0))
	fortress._starve_acc = float(f.get("starve", 0.0))
	fortress._survivor_acc = float(f.get("survivor", 0.0))
	fortress.growth.troops_arrived = int(f.get("troops", Growth.TROOPS.size()))
	fortress.growth.unlocked.clear()
	for k in f.get("unlocked", []):
		fortress.growth.unlocked[str(k)] = true
	fortress.seen_goods.clear()
	for k in f.get("seen_goods", []):
		fortress.seen_goods[str(k)] = true
	fortress.growth._unlock_init = false   # beim nächsten Prüfen still nachtragen (alte Spielstände: alles, was schon steht)
	fortress.livestock.herd = {}
	for k in f.get("herd", {}):
		fortress.livestock.herd[str(k)] = int(f["herd"][k])
	fortress.livestock.sheep_came = bool(f.get("sheep_came", false))
	var fe: Array = f.get("feast", [false, 0.0, 0.0, 0])   # Stufe 8: Dorffest
	fortress.life.feast_planned = bool(fe[0])
	fortress.life.feast_t = float(fe[1])
	fortress.life.feast_cool = float(fe[2])
	fortress.life.feasts_held = int(fe[3])
	var wish: Dictionary = f.get("armor_wish", {})
	fortress.crafting.set_wish(wish if ArmorData.ZONES.has(wish.get("zone", "")) else {})
	fortress.crafting.gear_orders = []
	for o in f.get("gear_orders", []):
		if o is Dictionary and GearData.DEFS.has(str(o.get("slot", ""))) and not o.has("word"):   # "word": bis 24.12. Runenwörter
			fortress.crafting.gear_orders.append({"slot": str(o["slot"]), "made": bool(o.get("made", false))})
	_apply_buildings(f.get("buildings", []))
	get_tree().get_first_node_in_group("forest").clear_buildings(true)
	fortress.paths.load_data(f.get("paths", {}))
	fortress.paths_out.load_data(f.get("paths_out", {}))
	fortress.livestock.house_animals()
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
	fortress.crafting.lantern_grade = int(f.get("lantern", 1))
	fortress.crafting.techs.clear()
	for t in f.get("techs", []):
		if Crafting.TECHS.has(str(t)):
			fortress.crafting.techs[str(t)] = true
	fortress.day_time = float(f.get("day_time", 0.0))
	fortress.transport.porters_wanted = int(f.get("porters", 0))
	if not f.get("mule", {}).is_empty():
		fortress.add_mule(Vector3.ZERO)
		fortress.mule.load_data(f["mule"])
	fortress.council.load_data(f.get("council", {}))
	fortress.hearth.load_data(f.get("hearth", {}))
	fortress._last_phase = fortress.phase()
	var hg: Array = f.get("hut_gardens", [])
	var homes := _homes(hg.size())
	for i in homes.size():
		if bool(hg[i][0]):
			homes[i].veg = maxf(homes[i].veg, float(hg[i][1]))
			homes[i].make_garden()
	for h in fortress.huts:
		h.residents.clear()
	for i in mini(list.size(), fortress.residents.size()):
		var hi := int(list[i].get("house", -1))
		if hi >= 0 and hi < homes.size():
			fortress.residents[i].house = homes[hi]
			homes[hi].move_in(fortress.residents[i])
	for h in fortress.huts:
		h.update_label()
	fortress.life.graves = f.get("graves", [])
	fortress.life.burials = f.get("burials", [])
	fortress.life.restless = f.get("restless", {})
	fortress.life.update_graves()
	fortress.musings.load_data(f.get("musings", []))
	fortress.livestock.away = f.get("away", []).filter(func(a): return a is Array and a.size() > 2)   # 19.12.: nur noch Tiersuche
	var tl: Dictionary = f.get("tools", {})
	for k in fortress.crafting.tools:
		fortress.crafting.tools[k] = int(tl.get(k, 0))
	# Pfeile (neunter Chat): liegen gebliebene wieder hinlegen
	for p in get_tree().get_nodes_in_group("arrow_piles"):
		p.queue_free()
	for p in get_tree().get_nodes_in_group("gear_drops"):
		p.queue_free()
	Remains.load_all(get_parent(), f.get("remains", []))
	for e in f.get("gear_drops", []):
		if GearData.WATCH.has(str(e[2])):
			fortress.crafting.add_gear_drop(Vector3(float(e[0]), 0, float(e[1])), str(e[2]))
	for e in f.get("arrow_piles", []):
		if float(e[2]) >= 1.0:
			fortress.defense.add_arrow_pile(Vector3(float(e[0]), 0, float(e[1])), float(e[2]))
	fortress.labor._assign_jobs()


## Die n gespeicherten Häuser (alte Wohnwaben hatten bis zu sechs, die auf weniger Häuser mit Geschossen verteilt sind).
func _homes(n: int) -> Array:
	return range(n if not fortress.huts.is_empty() else 0).map(func(i): return fortress.huts[i * fortress.huts.size() / n])


## Bis 30.12. waren zwei, dann drei Häuser um einen Brunnen ein Gebäude (Wohnwabe, fünf Stufen, je Stufe ein Geschoss mehr).
const OLD_COURT := [[Vector3(-3.8, 0, -3.6), false], [Vector3(1.2, 0, -3.8), false], [Vector3(-4.0, 0, 1.2), true]]


## Daraus werden einzelne Wohnhäuser an denselben Stellen.
static func _split_court(e: Dictionary) -> Array:
	var lvl := int(e["level"])
	return range(mini(lvl + 1, 3) if lvl > 0 else 1).map(func(i):
		var d := e.duplicate(true)
		d["x"] = float(e["x"]) + OLD_COURT[i][0].x
		d["z"] = float(e["z"]) + OLD_COURT[i][0].z
		d["fx"] = OLD_COURT[i][1]
		var floors: int = (lvl + 3 - i) / 3 if lvl > 0 else 0
		d["level"] = 3 if floors == 2 and lvl > 3 else floors
		return d)


## Seit dem 1.1.2027 gibt es jedes Gebäude außer dem Wohnhaus nur einmal: Aus alten Ständen wird das höchste seiner Art der
## Betrieb, die anderen werden an ihrem Platz seine Flügel. Was sie an Waren hatten, was zu viel ist und ein zweiter Weg der
## vierten Stufe kommt als Gut -> Menge zurück.
static func _join_doubles(list: Array) -> Dictionary:
	var back := {}
	var give := func(c: Dictionary): for g in c: back[g] = back.get(g, 0.0) + float(c[g])
	var main := {}
	for e in list:
		var old: Variant = main.get(e["kind"])
		if old == null or [int(e["level"]), int(e.get("path", "") != "")] > [int(old["level"]), int(old.get("path", "") != "")]:
			main[e["kind"]] = e
	for e in list.duplicate():
		var m: Dictionary = main[e["kind"]]
		if is_same(m, e) or e["kind"] == "house":
			continue
		list.erase(e)
		give.call(e.get("input", {}))
		give.call(e.get("output", {}))
		if e.get("path", "") != "":
			give.call(Config.path_cost)
		if int(e["level"]) == 0:
			continue                   # Baustelle
		if e["kind"] in BuildingData.NO_GROWTH or m.get("wings", []).size() >= Config.max_wings:
			give.call(BuildingData.kind_cost(e["kind"]))
			continue
		m.get_or_add("wings", []).append([e["x"], e["z"], e.get("fx"), 0])
		if int(m.get("wanted", -1)) >= 0:
			m["wanted"] = int(m["wanted"]) + mini(maxi(int(e.get("wanted", 0)), 0), Config.wing_jobs)
	return back


func _apply_buildings(saved: Array) -> void:
	var list := []
	for e in saved:
		if str(e["kind"]) in GONE_KINDS:
			continue   # gestrichen (Baustelle oder Gebäude aus älteren Spielständen)
		if e["kind"] == "church":
			e["kind"] = "altar"   # 19.12.: Kloster und Altar sind eins
		if e["kind"] == "orchard":
			e["kind"] = "herbgarden"   # 19.12.: der Obstgarten ist Stufe 2 des Kräutergartens
			e["level"] = maxi(int(e.get("level", 0)), 1)
		list.append_array(_split_court(e) if e["kind"] == "house" and not e.has("fx") else [e])
	var back := _join_doubles(list)
	for e in list:
		var kind := str(e["kind"])
		var lvl := int(e.get("level", 0))
		var b: Node3D = fortress.construction.add_site(kind, Vector3(float(e["x"]), 0, float(e["z"])), e.get("fx"))
		b.path = str(e.get("path", ""))
		b.floors = int(e.get("floors", 0))
		for i in mini(lvl, b.max_level()):
			b.improve()
		for w in e.get("wings", []):
			b.add_wing(Wing.new(b, Vector3(float(w[0]), 0, float(w[1])), BuildingData.faces_x(kind, Vector3(float(w[0]), 0, float(w[1]))) if w[2] == null else bool(w[2]), int(w[3])), true)
		if e.get("moved", false):
			b.take_down()              # wurde beim Speichern gerade versetzt
		b.wanted = int(e.get("wanted", -1)) if int(e.get("wanted", -1)) >= 0 else b.capacity()
		b.progress = float(e.get("progress", 0.0))
		if not e.get("project", {}).is_empty():
			b.begin(e["project"], b.progress)
		for k in e.get("limits", {}):
			b.limits[str(k)] = int(e["limits"][k])
		b.breed = bool(e.get("breed", true))
		b.keep = int(e.get("keep", 0))
		b.cart = bool(e.get("cart", false))
		b.prayed_day = int(e.get("prayed", 0))
		b.night_work = bool(e.get("night", false))
		b.priority = bool(e.get("prio", false))
		for k in e.get("output", {}):
			b.output[str(k)] = float(e["output"][k])
		for k in e.get("input", {}):
			b.input[str(k)] = float(e["input"][k])
		for i in mini(e.get("beds", []).size(), b.beds.size()):
			if not e["beds"][i].is_empty():
				b.beds[i].restore(e["beds"][i], 0.0)
		if b.is_field():
			var st: Array = e.get("cell_state", [])
			var tt: Array = e.get("cell_t", [])
			for i in mini(st.size(), b.farming.cell_state.size()):
				b.farming.cell_state[i] = int(st[i])
				b.farming.cell_t[i] = float(tt[i]) if i < tt.size() else 0.0
			b.farming.grow(0.0)
		b.update_label()
	for g in back:
		fortress.add_good(g, back[g])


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
	player.set_armor(ArmorData.load_data(p.get("armor", {}), p.get("gear", [])))
	player.runes.load_data(p.get("runes", {}), p.get("sockets", {}))
	player.builds.load_data(p.get("builds", {}))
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
	if p.has("bought_forms"):   # bis 20.12. in der Kampfschule gekauft: einmal gratis ins Legacy
		var e := erbe()
		var have: Dictionary = e.get("forms", {})
		for f in p["bought_forms"]:
			var flv := int(p.get("form_levels", {}).get(f, 2 if Array(p.get("boosted_forms", [])).has(f) else 1))
			have[f] = maxi(int(have.get(f, 0)), flv)
		e["forms"] = have
		erbe_write(e)
	bar.run_forms.clear()
	var rf: Dictionary = p.get("run_forms", {})
	for f in rf:
		bar.run_forms[f] = int(rf[f])
	bar.active = true   # die Leiste ist immer an (Knopf „Leiste an/aus“ entfernt)
	player.madness.value = float(p.get("madness", 0.0))
	# die „Umgekehrte Sanduhr“ ist jetzt das „Pendel“
	player.talismans.assign(Array(p.get("talismans", [])).map(func(x): return "pendulum" if x == "hourglass" else x))
	player.equipped.assign(Array(p.get("equipped", [])).map(func(x): return "pendulum" if x == "hourglass" else x))
	bar.index = 0
	bar.progress = 0.0
	bar.pending_mods.clear()
	bar.reset_cycle()
