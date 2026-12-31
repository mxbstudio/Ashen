## Chronik eines Laufs: schreibt mit, was der Rückblick am Laufende erzählt (ui/chronicle_page.gd). Gespeichert mit dem Lauf
## (Run.save_data), danach an der Totenmaske in der Ahnengruft.
class_name Chronicle
extends RefCounted

static var log := fresh()
static var _burst: Array = []      # Zeiten der letzten Kills des Hüters


static func fresh() -> Dictionary:
	return {"nights": [], "dead": [], "hold": {}, "best": {}}


## Belagerung vorbei: Art, gehalten?, Angreifer, tiefster Stand des Tors (0–1)
static func night(day: int, art: String, held: bool, foes: int, low: float, boss := "", big := false) -> void:
	log["nights"].append({"n": day, "art": art, "held": held, "foes": foes, "low": snappedf(low, 0.01), "boss": boss})
	if held and low < 0.35:
		moment("gate", 1.0 + (0.35 - low) * 6.0, {"n": day, "low": low})
	if held and boss != "":
		moment("boss", 2.2 if big else 1.2, {"n": day, "boss": boss})


static func fell(r: Resident, day: int, place: String, cause: String, foe: String) -> void:
	log["dead"].append({"name": r.res_name, "n": day, "place": place, "cause": cause, "foe": foe, "kin": r.bond_name, "child": r.is_child(),
			"forged": r.forged})


## Ein Bewohner hat einen Angreifer getötet.
static func slew(who: String, day: int) -> void:
	var h: Array = log["hold"].get(who, [0, day, day])   # Tote Feinde, erste und letzte Nacht
	log["hold"][who] = [h[0] + 1, h[1], day]


## Der Hüter hat getötet: Wie viele in 4 s?
static func keeper_slew(day: int, now: float) -> void:
	_burst.append(now)
	while now - _burst[0] > 4.0:
		_burst.pop_front()
	if _burst.size() >= 12:
		moment("storm", 0.8 + 0.5 * log(_burst.size() / 12.0) / log(2.0), {"n": day, "kills": _burst.size()})


## Bester Moment je Art; der beste von allen steht in der Chronik.
static func moment(kind: String, v: float, d: Dictionary) -> void:
	if v > log["best"].get(kind, {}).get("v", 0.0):
		d["v"] = snappedf(v, 0.01)
		log["best"][kind] = d


# --- Seite am Laufende (ui/chronicle_page.gd) -----------------------------------------------------------------------

## Wessen Erinnerung das letzte Wort bekommt (die erste, die noch jemand hat)
const VOICES := ["saved", "blame", "forged", "dead", "broken", "kept", "spoke", "sat", "breach", "child", "love", "comforted", "wound", "rest", "home", "feast"]


## Alles für die Seite, fertig in Worten. folk = Überlebende: {name, traits, mind: Erinnerungen}. last = Art des Augenblicks
## im vorigen Lauf (nicht zweimal dieselbe).
static func page(l: Dictionary, won: bool, held: int, goal: int, folk: Array, last := "") -> Dictionary:
	var dead: Array = l["dead"]
	var nights: Array = l["nights"].map(func(n): return n.merged({"dead": dead.filter(func(x): return int(x["n"]) == int(n["n"])).size()}))
	var where: String = Run.LAGEN[Run.lage]["name"]
	var out := {"won": won, "goal": goal - 1, "nights": nights,
		"title": "%s night%s" % [_word(held), "" if held == 1 else "s"],
		"sub": "%s, %s. %s" % [Run.ORIGINS.get(Run.origin, {"name": "Strangers"})["name"], where.to_lower(),
				"The fire burns on." if won else "Then the fire went out."]}
	# Bester Augenblick
	var kind := ""
	for k in l["best"]:
		if kind == "" or kind == last or (k != last and l["best"][k]["v"] > l["best"][kind]["v"]):
			kind = k
	out["kind"] = kind
	out["moment"] = _moment(kind, l["best"].get(kind, {}))
	# Wer das Tor hielt
	var top := ""
	for who in l["hold"]:
		if top == "" or l["hold"][who][0] > l["hold"][top][0]:
			top = who
	if top == "":
		out["holder"] = ["The Keeper", "No one else stood there."]
	else:
		var h: Array = l["hold"][top]
		var end: Array = dead.filter(func(x): return x["name"] == top)
		out["holder"] = [top, "%d slain, the first on night %d. %s" % [h[0], h[1],
				"Fell on night %d." % end[0]["n"] if not end.is_empty() else ("Still standing." if won else "Stood to the end.")]]
	# Wer fiel: wer jemanden zurückließ, zuerst
	var alive := folk.map(func(r): return r["name"])
	var list := dead.duplicate()
	list.sort_custom(func(a, b): return _weight(a, alive) > _weight(b, alive))
	out["dead_title"] = "Did not see the morning" if not dead.is_empty() else ("No one died" if won else "The last night")
	if list.size() > 8:   # eine Nacht, die das Dorf brach: erst die Zahlen, dann ein paar Namen
		var by := nights.filter(func(n): return n["dead"] > 0)
		by.sort_custom(func(a, b): return a["dead"] > b["dead"])
		out["dead"] = by.slice(0, 2).map(func(n): return [str(int(n["dead"])), "on night %d" % n["n"]])
		if list.size() > by[0]["dead"] + (by[1]["dead"] if by.size() > 1 else 0):
			out["dead"].append([str(int(list.size() - by[0]["dead"] - by[1]["dead"])), "on other nights"])
		out["dead"].append(["", "%s, %s, %s among them" % [list[0]["name"], list[1]["name"], list[2]["name"]]])
		out["quote"] = _quote(folk, held + 1)
		return out
	out["dead"] = list.slice(0, 4 if list.size() <= 4 else 3).map(func(x): return [x["name"], "night %d, %s" % [x["n"],
			"of hunger" if x["cause"] == "hunger" else ("in the woods" if x["place"] == "woods" else "by the " + x["place"])]])
	if list.size() > 4:
		out["dead"].append(["", "and %d more" % (list.size() - 3)])
	elif list.is_empty():
		out["dead"] = [["", "All %d saw the morning." % folk.size()]] if won else [["", "The dark took all %d at once." % folk.size()]]
	out["quote"] = _quote(folk, held + 1)
	return out


static func _word(n: int) -> String:
	if n <= 20 or n > 99:
		return "No" if n == 0 else (str(n) if n > 99 else Run.NUMBERS[n])
	return ["twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"][n / 10 - 2] + ("-" + Run.NUMBERS[n % 10] if n % 10 else "")


static func _weight(x: Dictionary, alive: Array) -> float:
	return (4.0 if x["child"] else 0.0) + (3.0 if x["forged"] else 0.0) + (2.0 if x["kin"] in alive else 0.0) + x["n"] * 0.01


static func _moment(kind: String, m: Dictionary) -> String:
	match kind:
		"gate": return "Night %d. The gate held with %d percent left." % [m["n"], maxi(roundi(m["low"] * 100), 1)]
		"boss": return "Night %d. %s fell before the gate." % [m["n"], m["boss"]]
		"storm": return "Night %d. %d fell in four seconds." % [m["n"], m["kills"]]
		"saved": return "Night %d. %s was as good as dead. You came." % [m["n"], m["who"]]
	return ""


## Ein Satz aus dem Mund eines Überlebenden: seine Erinnerung, seine Stimme (MusingData).
static func _quote(folk: Array, day: int) -> Array:
	for k in VOICES:
		for r in folk:
			for m in r["mind"]:
				if m["kind"] != k:
					continue
				var ok := func(x): return not "|" in x and not "{d}" in x
				var facts: Array = MusingData.LINES[k]["fact"].filter(ok)
				var voice := "all"
				for t in r["traits"]:
					if MusingData.VOICE.has(t):
						voice = MusingData.VOICE[t]
						break
				var own: Array = MusingData.LINES[k].get(voice, MusingData.LINES[k]["all"]).filter(ok)
				var i := absi(hash(r["name"]))
				return [("%s %s" % [facts[i % facts.size()], own[i / 7 % own.size()]]).format({"n": m["who"], "p": m["place"]}),
						"%s, who %s on night %d" % [r["name"], ResidentMind.KINDS[k][4].format({"n": m["who"]}), m["day"]]]
	return ["Nobody is left to say it.", ""] if folk.is_empty() else ["Ask me again when it is light.", folk[0]["name"]]
