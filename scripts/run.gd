## Ein Lauf (16.12., Wiederspielwert Teil 2): Herkunft (wer mit dir durchs Tor kam) und Glut-Grad (so viele Flüche,
## je Grad +Config.glut_bonus Asche fürs Erbe). Gewählt im Startfenster (ui/main_menu.gd), gespeichert im
## Spielstand ("run"). Flüche und Herkunft verändern Config-Werte (nach dem Laden neu angewandt, apply_config);
## Waren, Tiere, Freischaltungen und Held gibt es einmal beim Start (apply_start).
class_name Run
extends RefCounted

## Herkunft: Name, Text, Waren der Vorhut (dazu), Faktor auf alle Waren (Vorhut und Trupps), Leute im Hauptzug (±),
## Tiere im Hauptzug (dazu), sofort baubare Gebäude, Stimmung (±), Held Leben (+), Config-Faktoren, Erbe-Preis (0 = offen).
const ORIGINS := {
	"bauern": {"name": "Farmers", "text": "more livestock and grain, few weapons",
		"goods": {"getreide": 30}, "animals": {"huhn": 4, "kuh": 1, "schwein": 1}, "weapons": 0.0, "price": 0},
	"koehler": {"name": "Charcoal Clan", "text": "charcoal and Charcoal Pit from the start, little grain",
		"goods": {"holzkohle": 20, "holz": 20, "getreide": -12}, "unlock": ["charcoal"], "price": 0},
	"fluechtlinge": {"name": "City Refugees", "text": "many people (+4), almost no goods",
		"people": 4, "factor": 0.5, "price": 0},
	"bergleute": {"name": "Miners", "text": "tools, stone and ore, mine from the start – 2 fewer people",
		"goods": {"werkzeug": 4, "stein": 20, "eisenerz": 10}, "unlock": ["mine"], "people": -2, "price": 60},
	"moenche": {"name": "Monks", "text": "madness rises 30 % slower, mood +10 – 2 fewer people, few weapons",
		"goods": {"heilkraeuter": 15}, "mood": 10.0, "people": -2, "weapons": 0.3,
		"config": {"madness_dark_rate": 0.7}, "price": 80},
	"soeldner": {"name": "Mercenaries", "text": "spears, bows, arrows, hero +40 health – mood −10",
		"goods": {"speere": 6, "boegen": 4, "pfeile": 100}, "hp": 40.0, "mood": -10.0, "price": 100},
}
## Lagen (16.12., Teil 3): wie es draußen vor der Mauer aussieht. "skip"/"rock" = Anteil leerer Plätze bzw. Felsen im
## Wald draußen (world._make_obstacles, dazu ein eigener Zufall je Lauf). Erbe-Preis wie bei den Herkünften.
const LAGEN := {
	"bach": {"name": "By the Brook", "text": "forest as usual, fish are easier to catch",
		"config": {"fisherhut_seconds": 0.7}, "skip": 0.25, "rock": 0.12, "price": 0},
	"steinhang": {"name": "Stony Slope", "text": "many rocks, faster stone and ore, but little forest",
		"goods": {"stein": 15}, "config": {"quarry_seconds": 0.7, "mine_seconds": 0.75}, "skip": 0.5, "rock": 0.4, "price": 50},
	"wald": {"name": "Dead Wood", "text": "dense forest, wood aplenty, hardly any rocks",
		"goods": {"holz": 25}, "config": {"tree_regrow": 0.6}, "skip": 0.08, "rock": 0.03, "price": 50},
	# 31.12. (Max, Ort der Kampagne „The Last Road“): kein Baum, das Feuer brennt mit den Erschlagenen (remains.gd). "ruins" =
	# [Gebäude, ungefährer Platz, steht schon] einer verlassenen Mine und halber Häuser; "boss" verschiebt die Reihe der Bosse.
	"bonereach": {"name": "Bonereach", "text": "not a single tree, much stone and ore – the fire eats the dead. Whoever you leave lying outside rises again at the next bell",
		"goods": {"holz": 15, "stein": 25, "eisenerz": 10, "bretter": 6, "werkzeug": 2}, "config": {"quarry_seconds": 0.75, "mine_seconds": 0.75},
		"treeless": true, "skip": 0.3, "rock": 0.2, "boss": 2, "price": 0,
		"ruins": [["mine", Vector3(22, 0, -4), true], ["house", Vector3(-10, 0, 8), false], ["storehouse", Vector3(12, 0, 4), false]]},
}

## Waffen (für "weapons": Faktor auf diese Waren der Trupps)
const WEAPONS := ["speere", "boegen", "pfeile"]

## Flüche: Name, Text, Config-Faktoren (bzw. "set" für feste Werte)
const CURSES := {
	"winter": {"name": "Bitter Winter", "text": "the fire eats a third more wood", "config": {"fire_seconds_per_wood": 0.75}},
	"blutmond": {"name": "Blood Moon", "text": "enemies grow stronger faster each day", "config": {"enemy_power_per_day": 1.5}},
	"kraehen": {"name": "Crow Plague", "text": "crows from night 3 and twice as often",
		"config": {"crow_sturm_chance": 2.0}, "set": {"crow_night": 3}},
	"mager": {"name": "Barren Land", "text": "fields grow 30 % slower", "config": {"field_grow_seconds": 1.3}},
	"hunger": {"name": "Hungry Mouths", "text": "everyone eats a quarter more", "config": {"food_seconds_per_person": 0.8}},
	"wahn": {"name": "Nights of Madness", "text": "madness rises 30 % faster outside", "config": {"madness_dark_rate": 1.3}},
}
const GLUT_MAX := 5

## Ahnengruft (19.12., Max): Messwerte eines Laufs (stats) → Totenmaske mit Segen (was am besten lief) und Last (was am
## schlechtesten lief). Je Messwert: Bezugswert je Nacht (zum Vergleichen), Name, Text (%s = Skill bzw. Gegner) und
## Wirkung wie bei Herkunft/Flüchen ("config", "goods", "people", "mood") oder eigene Schlüssel (siehe Nutzer).
const BOONS := {
	"kills": {"ref": 25.0, "name": "Fury", "text": "%s deals 25 %% more damage", "skill_dmg": 0.25},
	"mad_heal": {"ref": 20.0, "name": "Serenity", "text": "madness fades 50 % faster at the fire",
		"config": {"madness_fire_recover": 1.5}},
	"healed": {"ref": 40.0, "name": "Mercy", "text": "all your healing +25 %", "heal": 0.25},
	"saved": {"ref": 2.0, "name": "The Saved Follow", "text": "3 more people come with the main troop", "people": 3},
	"gathered": {"ref": 8.0, "name": "Laden Hands", "text": "25 wood and 15 stone at once",
		"goods": {"holz": 25, "stein": 15}},
	"built": {"ref": 1.0, "name": "Builder's Hands", "text": "construction 20 % faster", "config": {"build_seconds": 0.8, "build_per_good": 0.8}},
}
const BURDENS := {
	"mad_gain": {"ref": 20.0, "name": "Haunted", "text": "30 madness at once", "madness": 30.0},
	"dead": {"ref": 0.3, "name": "Mourning", "text": "mood −10 at once", "mood": -10.0},
	"gate": {"ref": 0.15, "name": "The Gate Remembers", "text": "the gate has 20 % less health",
		"config": {"gate_health": 0.8, "gate_health_2": 0.8, "gate_health_3": 0.8, "gate_health_4": 0.8}},
	"hurt": {"ref": 120.0, "name": "Old Wound", "text": "%s deal 25 %% more damage to you", "foe_dmg": 0.25},
	"deaths": {"ref": 0.3, "name": "Frail Flesh", "text": "15 less health", "hp": -15.0},
}
## Gegnerarten (Dateiname des Skripts) für Texte und den Erzfeind
const FOES := {"crawler": "Crawlers", "lighteater": "Lighteaters", "lost": "Lost Ones", "shieldbearer": "Shieldbearers",
	"slinger": "Slingers", "breaker": "Breakers", "crow": "Ash Crows", "boss": "Bosses", "wiedergaenger": "Restless Dead"}
const BEARERS := ["crawler", "lighteater", "lost", "shieldbearer", "slinger", "breaker"]   # können Erzfeind sein
const NAMES := ["Edric", "Osric", "Aldous", "Wulfric", "Godwin", "Anselm", "Bertram", "Leofric", "Hugh", "Cuthbert",
	"Oswin", "Ranulf", "Thurstan", "Ambrose", "Gervase", "Odo"]

static var origin := ""            # "" = alter Spielstand ohne Herkunft
static var lage := "bach"
static var world_seed := 0         # 0 = fester Wald wie früher (alte Spielstände)
const MAP_V := 3                   # 22.12.: große Karte (outland.gd); 24.12.: Eingang der Gruft; ältere Stände: Dorf bleibt, draußen wird neu angelegt
static var pending := ""           # nach dem Neuladen der Szene: "start" (neuer Lauf) oder "load" (Spielstand)
static var glut := 0
static var curses: Array = []
static var first := false           # begann mit der ersten Nacht: Knöpfe kommen nach und nach (FirstNight.row)
static var late := 0               # 31.12.: so viele Flüche kamen im endlosen Lauf schon dazu (siege._milestones)
static var stats := {}              # Messwerte dieses Laufs (Ahnengruft)
static var mask := {}               # getragene Totenmaske ({} = keine)
static var offered := {}            # 19.12. (Max): Maske, die vor dem Tor liegt, bis der Held sie aufhebt
static var nemesis := {}            # Maske, die der Erzfeind in diesem Lauf trägt ({} = keiner)
static var rival := {}              # der beste Lauf, er wartet in der Ruine (zones/ruin.gd)


## Neuer Lauf: Werte merken und Config anpassen (Config wurde beim Neustart zurückgesetzt).
static func begin(o: String, l: String, g: int, c: Array, m := {}, foe := {}, last := "") -> void:
	origin = o
	first = false
	stats = {}
	Chronicle.book = Chronicle.fresh(last)
	mask = {}
	offered = m
	rival = Ruin.best()
	nemesis = {} if foe.get("id") == rival["mask"]["id"] else foe   # er wartet schon in seiner Ruine
	lage = l
	world_seed = randi() % 100000 + 1
	glut = g
	curses = c.duplicate()
	late = 0
	apply_config()


## Bonereach: kein Baum weit und breit, Brennstoff und Baustoff sind die Gefallenen.
static func treeless() -> bool:
	return LAGEN.get(lage, {}).get("treeless", false)


## Herkunft, Lage und Flüche (alles, was Werte ändert)
static func _mods() -> Array:
	var mods: Array = [ORIGINS.get(origin, {}), LAGEN.get(lage, {}) if origin != "" else {}]
	for id in curses:
		mods.append(CURSES.get(id, {}))
	return mods + _mask_mods()


## 20.12. (Max): Segen und Last gestaffelt (p, bp aus make_mask; alte Masken 1,0), dazu Fluchbrecher: Flüche, die
## der Ahne besiegt hat, wirken nur halb.
static func _mask_mods() -> Array:
	if mask.is_empty():
		return []
	var mods := [_scaled(BOONS.get(mask.get("boon", ""), {}), mask.get("p", 1.0)),
			_scaled(BURDENS.get(mask.get("burden", ""), {}), mask.get("bp", 1.0))]
	for id in curses:
		mods.append(_broken(id))
	return mods


## Fluchbrecher: nimmt die halbe Wirkung eines Fluchs zurück, den der Ahne der getragenen Maske überstanden hat.
static func _broken(id: String) -> Dictionary:
	var half := {}
	if mask.get("won", false) and id in mask.get("curses", []):
		for k in CURSES[id].get("config", {}):
			var c: float = CURSES[id]["config"][k]
			half[k] = (1.0 + (c - 1.0) * 0.5) / c
	return {"config": half}


## Endloser Lauf: ein weiterer Fluch, der noch nicht wirkt (aus dem Lauf-Zufall; "" = es gibt keinen mehr).
static func late_curse() -> String:
	late += 1
	var rest := CURSES.keys().filter(func(id): return not id in curses)
	if rest.is_empty():
		return ""
	var id: String = rest[hash([world_seed, "curse", late]) % rest.size()]
	curses.append(id)
	apply_config([CURSES[id], _broken(id)])
	return id


static func _scaled(def: Dictionary, f: float) -> Dictionary:
	var d := def.duplicate(true)
	for k in d.get("config", {}):
		d["config"][k] = 1.0 + (d["config"][k] - 1.0) * f
	for k in d.get("goods", {}):
		d["goods"][k] = roundi(d["goods"][k] * f)
	for k in ["skill_dmg", "heal", "foe_dmg", "madness", "mood", "hp"]:
		if d.has(k):
			d[k] *= f
	if d.has("people"):
		d["people"] = maxi(roundi(d["people"] * f), 1)
	return d


static func apply_config(mods := _mods()) -> void:
	for m in mods:
		for k in m.get("config", {}):
			Config.set(k, Config.get(k) * m["config"][k])
		for k in m.get("set", {}):
			Config.set(k, m["set"][k])


## Einmal beim Start eines neuen Laufs: Waren, Freischaltungen, Stimmung, Held.
static func apply_start(fortress: Node, player: Node) -> void:
	var o: Dictionary = ORIGINS.get(origin, {})
	var f: float = o.get("factor", 1.0)
	for g in fortress.stock.keys():
		fortress.stock[g] *= f
	for m in _mods():
		for g in m.get("goods", {}):
			fortress.add_good(g, float(m["goods"][g]))
	for k in o.get("unlock", []):
		fortress.growth.unlocked[k] = true
	_apply_hero(_mods(), fortress, player)
	player.health = player.max_hp()
	place_mask(fortress)
	_lay_out(fortress)


## Was der Ort von selbst mitbringt (Bonereach): Ruinen im Lager und seine letzte Wache, die noch vor dem Tor liegt – der erste
## Brennstoff, und die ersten, die aufstehen.
static func _lay_out(fortress: Node) -> void:
	await fortress.get_tree().process_frame   # beim Start baut die Szene noch ihre Kinder auf
	for r in LAGEN[lage].get("ruins", []):
		fortress.construction.add_ruin(r[0], r[1], r[2])
	if not treeless():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	for i in Config.remains_start:
		Remains.lay(fortress.get_parent(), Vector3(rng.randf_range(-11, 11), 0, rng.randf_range(-38, -24)),
				"wiedergaenger" if i % 4 else "shieldbearer", rng.randf() * TAU)


static func _apply_hero(mods: Array, fortress: Node, player: Node) -> void:
	for m in mods:
		for r in fortress.residents:
			r.mind.calm = clampf(r.mind.calm + m.get("mood", 0.0), 0.0, 100.0)
		player.bonus_hp += m.get("hp", 0.0)
		player.madness.add(m.get("madness", 0.0))


## Die angebotene Totenmaske liegt vor dem Tor (draußen). Aufheben = tragen: Segen und Last wirken ab dann.
static func place_mask(fortress: Node) -> void:
	if offered.is_empty():
		return
	var gate: Node3D = fortress.get_tree().get_first_node_in_group("gate")
	var at: Vector3 = (gate.global_position if gate else Vector3(0, 0, -9.5)) + Vector3(1.6, 0, -3.5)
	at.y = 0.0
	await fortress.get_tree().process_frame   # beim Start baut die Szene noch ihre Kinder auf
	LootDrop.place(fortress.get_parent(), at, Color(0.85, 0.8, 0.7), "%s's Death Mask" % mask_title(offered), "mask",
			mask_text(offered), func() -> String: return wear(fortress), MaskArt.texture(offered))


static func wear(fortress: Node) -> String:
	mask = offered
	offered = {}
	var mods := _mask_mods()
	apply_config(mods)
	var player: Node = fortress.get_tree().get_first_node_in_group("player")
	for m in mods:
		for g in m.get("goods", {}):
			fortress.add_good(g, float(m["goods"][g]))
		if fortress.growth.troops_arrived >= 2:   # der Haupttrupp ist schon da: die Geretteten kommen gleich
			for k in int(m.get("people", 0)):
				fortress._add_resident(Vector3(-1.5 + k, 0, -9.0), fortress.new_identity())
	if player:
		_apply_hero(mods, fortress, player)
	# aus der Gruft nehmen (nach einem Sieg kehrt sie zurück, siehe save_game.credit_run)
	var save := fortress.get_tree().get_first_node_in_group("save")
	if save:
		var e: Dictionary = save.erbe()
		e["crypt"] = Array(e.get("crypt", [])).filter(func(c): return c.get("id") != mask.get("id"))
		save.erbe_write(e)
	fortress.get_tree().call_group("hud", "toast", "\u201c%s\u201d" % whisper(mask), 8.0)
	fortress.get_tree().call_group("hud", "toast", mask_text(mask).replace("\n", "  ·  "), 7.0)
	return BOONS.get(mask.get("boon", ""), {}).get("name", "")


## Für die Trupps (fortress.growth._troop_arrives): Leute, Waren, Tiere je nach Herkunft.
static func troop_people(i: int, n: int) -> int:
	if i == 1:
		for m in _mods():
			n += int(m.get("people", 0))
	return maxi(n, 0)


static func troop_good(g: String, n: float) -> float:
	var o: Dictionary = ORIGINS.get(origin, {})
	return n * o.get("factor", 1.0) * (o.get("weapons", 1.0) if WEAPONS.has(g) else 1.0)


static func troop_animals(i: int) -> Dictionary:
	return ORIGINS.get(origin, {}).get("animals", {}) if i == 1 else {}


## Erbe-Faktor des Glut-Grads
static func erbe_factor() -> float:
	return 1.0 + Config.glut_bonus * glut


static func save_data() -> Dictionary:
	return {"origin": origin, "lage": lage, "seed": world_seed, "map": MAP_V, "glut": glut, "curses": curses, "late": late, "stats": stats,
			"mask": mask, "offered": offered, "nemesis": nemesis, "rival": rival, "first": first, "log": Chronicle.book}


static func load_data(d: Dictionary) -> void:
	origin = str(d.get("origin", ""))
	lage = str(d.get("lage", "bach"))
	world_seed = int(d.get("seed", 0))
	glut = int(d.get("glut", 0))
	curses = Array(d.get("curses", []))
	late = int(d.get("late", 0))
	stats = d.get("stats", {})
	Chronicle.book = Chronicle.fresh().merged(d.get("log", {}), true)
	mask = d.get("mask", {})
	offered = d.get("offered", {})
	nemesis = d.get("nemesis", {})
	rival = d.get("rival", Ruin.best())
	first = d.get("first", false)
	apply_config()


static func summary() -> String:
	if origin == "":
		return ""
	var t: String = "%s · %s" % [ORIGINS[origin]["name"], LAGEN[lage]["name"]]
	if glut > 0:
		t += " · Ember %d" % glut
	if not curses.is_empty():
		t += " · " + ", ".join(curses.map(func(id): return CURSES[id]["name"]))
	if not mask.is_empty():
		t += " · %s's Mask" % mask["name"]
	return t


# --- Ahnengruft (19.12.) -----------------------------------------------------------------------------------------

## Messwert hochzählen (key = Zahl) bzw. in einer Liste (key = {sub: Zahl}, z. B. Kills je Skill).
static func count(key: String, n := 1.0, sub := "") -> void:
	if sub == "":
		stats[key] = stats.get(key, 0.0) + n
	else:
		var d: Dictionary = stats.get(key, {})
		d[sub] = d.get(sub, 0.0) + n
		stats[key] = d


static func _top(key: String) -> String:
	var d: Dictionary = stats.get(key, {})
	var best := ""
	for k in d:
		if best == "" or d[k] > d[best]:
			best = k
	return best


## Wert eines Messwerts (Listen zählen zusammen)
static func _stat(key: String) -> float:
	var v = stats.get(key, 0.0)
	if v is Dictionary:
		var s := 0.0
		for k in v:
			s += v[k]
		return s
	return v


## Gegnerart eines Angreifers (Skript-Dateiname; Geschosse zählen für den Werfer)
static func foe_kind(from: Node) -> String:
	if from == null or not is_instance_valid(from) or from.get_script() == null:
		return ""
	if from.is_in_group("boss"):
		return "boss"
	var k: String = from.get_script().resource_path.get_file().get_basename().trim_prefix("horde_")
	return k if FOES.has(k) else ""


## Am Laufende: Totenmaske aus den Messwerten. Segen = höchster Anteil am Bezugswert unter den guten Werten,
## Last = höchster unter den schlechten (bei Gleichstand zufällig). won = die erste Avatar-Nacht überstanden und das Feuer
## übergeben, fell = das Feuer ging aus.
static func make_mask(won: bool, nights: int, fell: bool) -> Dictionary:
	var n := float(maxi(nights, 1))
	var pick := func(defs: Dictionary) -> String:
		var best := ""
		var score := -1.0
		for k in defs:
			var s: float = _stat(k) / (defs[k]["ref"] * n) + randf() * 0.01
			if s > score:
				best = k
				score = s
		return best
	var m := {"id": Time.get_unix_time_from_system(), "name": NAMES[randi() % NAMES.size()], "won": won,
		"night": nights, "boon": pick.call(BOONS), "burden": pick.call(BURDENS), "skill": _top("kills"),
		"foe": _top("hurt"), "origin": origin, "lage": lage, "glut": glut, "curses": curses.duplicate()}
	# 20.12. (Max): Segen wächst mit Nächten und Glut, Last mit dem, wie schlimm es lief
	m["p"] = snappedf((0.4 + Config.mask_per_night * mini(nights, Config.avatar_every)) * (1.0 + Config.mask_per_glut * glut), 0.01)
	var b: Dictionary = BURDENS[m["burden"]]
	m["bp"] = snappedf(clampf(0.5 + 0.5 * _stat(m["burden"]) / (b["ref"] * n), 0.5, 1.5), 0.01)
	if m["skill"] == "":
		m["skill"] = "sickle"
	if fell:
		m["killer"] = str(stats.get("last_foe", ""))   # Rache: wer den letzten Treffer setzte
		if m["killer"] != "" and m["killer"] != "boss":
			m["foe"] = m["killer"]
	if m["foe"] == "" or m["foe"] == "boss":
		m["foe"] = "crawler"
	if fell:
		m["held"] = true   # ein Erzfeind trägt sie, bis man ihn im nächsten Lauf erschlägt
		m["bearer"] = m["foe"] if m["foe"] in BEARERS else "lost"
	return m


static func mask_title(m: Dictionary) -> String:
	return "%s %s" % ["Father" if m.get("won", false) else "Brother", m["name"]]


## Segen und Last einer Maske als Text
static func mask_text(m: Dictionary) -> String:
	var b: Dictionary = BOONS.get(m.get("boon", ""), {})
	var u: Dictionary = BURDENS.get(m.get("burden", ""), {})
	var sk: String = SkillData.DEFS.get(m.get("skill", ""), {}).get("name", "your strongest attack")
	var foe: String = FOES.get(m.get("foe", ""), "Crawlers")
	var bt: String = b.get("text", "")
	var ut: String = u.get("text", "")
	var t := "%s – %s\n%s – %s" % [b.get("name", ""), _scale_text(bt % sk if "%s" in bt else bt, m.get("p", 1.0)),
			u.get("name", ""), _scale_text(ut % foe if "%s" in ut else ut, m.get("bp", 1.0))]
	var legacy := ["Watch of the Fathers – his shade fights beside you when a boss comes" if m.get("won", false)
			else "Last Night – his shade fights beside you in night %d" % (int(m.get("night", 0)) + 1)]
	if FOES.has(m.get("killer", "")):
		legacy.append("Vengeance – %d %% more damage to %s" % [roundi(Config.mask_vengeance * 100), FOES[m["killer"]]])
	if m.get("won", false) and not m.get("curses", []).is_empty():
		legacy.append("Cursebreaker – %s only half as cruel" % ", ".join(m["curses"].map(func(id): return CURSES[id]["name"])))
	return t + "\n" + "  ·  ".join(legacy)


## Zahlen im Text mit der Stärke der Maske mitwachsen lassen (alle Wirkungen sind linear)
static func _scale_text(t: String, f: float) -> String:
	var re := RegEx.create_from_string("\\d+")
	var out := ""
	var at := 0
	for r in re.search_all(t):
		out += t.substr(at, r.get_start() - at) + str(maxi(roundi(int(r.get_string()) * f), 1))
		at = r.get_end()
	return out + t.substr(at)


## 20.12. (Max): die Stimme des Ahnen – eine Zeile aus seinem Lauf (beim Aufheben und in seiner Schicksalsnacht)
const NUMBERS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve",
	"thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"]
const TENS := ["twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]
## Zahl als Wort (ab 100 als Ziffern).
static func number(n: int, start := false) -> String:
	var t: String = str(n) if n > 99 else NUMBERS[n] if n < 20 else TENS[n / 10 - 2] + ("-" + NUMBERS[n % 10] if n % 10 else "")
	return t.left(1).to_upper() + t.substr(1) if start else t


static func whisper(m: Dictionary) -> String:
	var n := int(m.get("night", 0))
	var who: String = ORIGINS.get(m.get("origin", ""), {}).get("name", "")
	var foe: String = FOES.get(m.get("killer", m.get("foe", "")), "the dark")
	var lines: Array
	if m.get("won", false):
		lines = ["%s nights the fire burned. Keep it burning." % number(n, true), "I buried more than I saved. Do better.",
			"The bosses fall like anything else. Slowly.", "We came as %s. Not all of us left." % (who if who else "strangers")]
		if not m.get("curses", []).is_empty():
			lines.append("%s could not break us. It will not break you." % CURSES[m["curses"][0]]["name"])
	elif not m.has("killer"):   # hat sein Feuer übergeben
		lines = ["%s nights I held. Then I walked." % number(n, true), "I gave the fire away before it could die. Be braver."]
	else:
		var next := number(n + 1)
		lines = ["Night %s. The %s came through. I was alone." % [next, foe],
			"%s nights I held. Then the %s." % [number(n, true), foe],
			"Watch for the %s on night %s. They remember me." % [foe, next],
			"Do not let the fire die the way I did."]
		if who:
			lines.append("We were %s. We were not enough." % who)
	return lines[int(m.get("id", 0)) % lines.size()]


## Schicksalsnacht: die Nacht, in der der Ahne fiel (gefallen) bzw. jede Boss-Nacht (Sieg)
static func fate_night(day: int, boss: bool) -> bool:
	if mask.is_empty():
		return false
	return boss if mask.get("won", false) else day == int(mask.get("night", 0)) + 1


## Wert einer Masken-Wirkung, die keine Config ist ("skill_dmg", "heal", "foe_dmg"), 0 = keine
static func mask_bonus(key: String) -> float:
	var v := 0.0
	for m in _mask_mods():
		v += m.get(key, 0.0)
	return v
