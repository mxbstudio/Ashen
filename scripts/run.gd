## Ein Lauf (16.12., Wiederspielwert Teil 2): Herkunft (wer mit dir durchs Tor kam) und Glut-Grad (so viele Flüche,
## je Grad +Config.glut_bonus Asche fürs Erbe). Gewählt im Startfenster (ui/continue_panel.gd), gespeichert im
## Spielstand ("run"). Flüche und Herkunft verändern Config-Werte (nach dem Laden neu angewandt, apply_config);
## Waren, Tiere, Freischaltungen und Held gibt es einmal beim Start (apply_start).
class_name Run
extends RefCounted

## Herkunft: Name, Text, Waren der Vorhut (dazu), Faktor auf alle Waren (Vorhut und Trupps), Leute im Hauptzug (±),
## Tiere im Hauptzug (dazu), sofort baubare Gebäude, Stimmung (±), Held Leben (+), Config-Faktoren, Erbe-Preis (0 = offen).
const ORIGINS := {
	"bauern": {"name": "Bauern", "text": "mehr Vieh und Getreide, kaum Waffen",
		"goods": {"getreide": 30}, "animals": {"huhn": 4, "kuh": 1, "schwein": 1}, "weapons": 0.0, "price": 0},
	"koehler": {"name": "Köhlersippe", "text": "Holzkohle und Köhlerei gleich da, wenig Getreide",
		"goods": {"holzkohle": 20, "holz": 20, "getreide": -12}, "unlock": ["charcoal"], "price": 0},
	"fluechtlinge": {"name": "Stadtflüchtlinge", "text": "viele Leute (+4), fast keine Waren",
		"people": 4, "factor": 0.5, "price": 0},
	"bergleute": {"name": "Bergleute", "text": "Werkzeug, Stein und Erz, Mine gleich da – 2 Leute weniger",
		"goods": {"werkzeug": 4, "stein": 20, "eisenerz": 10}, "unlock": ["mine"], "people": -2, "price": 60},
	"moenche": {"name": "Mönche", "text": "Wahnsinn steigt 30 % langsamer, Stimmung +10 – 2 Leute weniger, kaum Waffen",
		"goods": {"heilkraeuter": 15}, "mood": 10.0, "people": -2, "weapons": 0.3,
		"config": {"madness_dark_rate": 0.7}, "price": 80},
	"soeldner": {"name": "Söldner", "text": "Speere, Bögen, Pfeile, Held +40 Leben – Stimmung −10",
		"goods": {"speere": 6, "boegen": 4, "pfeile": 100}, "hp": 40.0, "mood": -10.0, "price": 100},
}
## Lagen (16.12., Teil 3): wie es draußen vor der Mauer aussieht. "skip"/"rock" = Anteil leerer Plätze bzw. Felsen im
## Wald draußen (world._make_obstacles, dazu ein eigener Zufall je Lauf). Erbe-Preis wie bei den Herkünften.
const LAGEN := {
	"bach": {"name": "Am Bach", "text": "Wald wie gewohnt, Fische fangen sich leichter",
		"config": {"fisherhut_seconds": 0.7}, "skip": 0.25, "rock": 0.12, "price": 0},
	"steinhang": {"name": "Steinhang", "text": "viele Felsen, Stein und Erz schneller, aber wenig Wald",
		"goods": {"stein": 15}, "config": {"quarry_seconds": 0.7, "mine_seconds": 0.75}, "skip": 0.5, "rock": 0.4, "price": 50},
	"wald": {"name": "Toter Wald", "text": "dichter Wald, Holz im Überfluss, kaum Felsen",
		"goods": {"holz": 25}, "config": {"tree_regrow": 0.6}, "skip": 0.08, "rock": 0.03, "price": 50},
}

## Waffen (für "weapons": Faktor auf diese Waren der Trupps)
const WEAPONS := ["speere", "boegen", "pfeile"]

## Flüche: Name, Text, Config-Faktoren (bzw. "set" für feste Werte)
const CURSES := {
	"winter": {"name": "Kalter Winter", "text": "das Feuer frisst ein Drittel mehr Holz", "config": {"fire_seconds_per_wood": 0.75}},
	"blutmond": {"name": "Blutmond", "text": "Gegner werden jeden Tag schneller stärker", "config": {"enemy_power_per_day": 1.5}},
	"kraehen": {"name": "Krähenplage", "text": "Krähen ab Nacht 3 und doppelt so oft",
		"config": {"crow_sturm_chance": 2.0}, "set": {"crow_night": 3}},
	"mager": {"name": "Mageres Land", "text": "Felder wachsen 30 % langsamer", "config": {"field_grow_seconds": 1.3}},
	"hunger": {"name": "Hungrige Mäuler", "text": "jeder isst ein Viertel mehr", "config": {"food_seconds_per_person": 0.8}},
	"wahn": {"name": "Wahnsinnige Nächte", "text": "Wahnsinn steigt draußen 30 % schneller", "config": {"madness_dark_rate": 1.3}},
}
const GLUT_MAX := 5

static var origin := ""            # "" = alter Spielstand ohne Herkunft
static var lage := "bach"
static var world_seed := 0         # 0 = fester Wald wie früher (alte Spielstände)
static var pending := ""           # nach dem Neuladen der Szene: "start" (neuer Lauf) oder "load" (Spielstand)
static var glut := 0
static var curses: Array = []


## Neuer Lauf: Werte merken und Config anpassen (Config wurde beim Neustart zurückgesetzt).
static func begin(o: String, l: String, g: int, c: Array) -> void:
	origin = o
	lage = l
	world_seed = randi() % 100000 + 1
	glut = g
	curses = c.duplicate()
	apply_config()


## Herkunft, Lage und Flüche (alles, was Werte ändert)
static func _mods() -> Array:
	var mods: Array = [ORIGINS.get(origin, {}), LAGEN.get(lage, {}) if origin != "" else {}]
	for id in curses:
		mods.append(CURSES.get(id, {}))
	return mods


static func apply_config() -> void:
	for m in _mods():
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
		fortress.unlocked[k] = true
	for r in fortress.residents:
		r.mood = clampf(r.mood + o.get("mood", 0.0), 0.0, 100.0)
	player.bonus_hp += o.get("hp", 0.0)
	player.health = player.max_hp()


## Für die Trupps (fortress._troop_arrives): Leute, Waren, Tiere je nach Herkunft.
static func troop_people(i: int, n: int) -> int:
	return maxi(n + (int(ORIGINS.get(origin, {}).get("people", 0)) if i == 1 else 0), 0)


static func troop_good(g: String, n: float) -> float:
	var o: Dictionary = ORIGINS.get(origin, {})
	return n * o.get("factor", 1.0) * (o.get("weapons", 1.0) if WEAPONS.has(g) else 1.0)


static func troop_animals(i: int) -> Dictionary:
	return ORIGINS.get(origin, {}).get("animals", {}) if i == 1 else {}


## Erbe-Faktor des Glut-Grads
static func erbe_factor() -> float:
	return 1.0 + Config.glut_bonus * glut


static func save_data() -> Dictionary:
	return {"origin": origin, "lage": lage, "seed": world_seed, "glut": glut, "curses": curses}


static func load_data(d: Dictionary) -> void:
	origin = str(d.get("origin", ""))
	lage = str(d.get("lage", "bach"))
	world_seed = int(d.get("seed", 0))
	glut = int(d.get("glut", 0))
	curses = Array(d.get("curses", []))
	apply_config()


static func summary() -> String:
	if origin == "":
		return ""
	var t: String = "%s · %s" % [ORIGINS[origin]["name"], LAGEN[lage]["name"]]
	if glut > 0:
		t += " · Glut %d: %s" % [glut, ", ".join(curses.map(func(id): return CURSES[id]["name"]))]
	return t
