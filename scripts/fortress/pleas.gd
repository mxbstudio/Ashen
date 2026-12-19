## Bitten an den Hüter (19.12., Entwurf „Denkende Bewohner“ Schritt 4): Ist der Held tagsüber im Dorf und kein Kampf in
## der Nähe, kommt höchstens alle Config.plea_interval s ein Bewohner zu ihm und bittet um etwas – das Wichtigste zuerst:
## Vorschlag des Rats (vom Vorsteher), Warnung (Feuer/Essen → Vorrang für einen Tag), Trost nach einem Todesfall, ein
## Dach für ein Paar, ein Botengang (der Held bringt Holz/Nahrung/Stein ins Lager), oder – bei Einfältigen öfter – nur
## ein paar Worte. Die Karte (ui/request_card.gd) hält das Spiel nicht an. Keine Belohnung für den Held (Max): erfüllte
## Bitten heben Stimmung und Treue des Bewohners, abgelehnte oder vergessene senken sie ein wenig. Versprechen sind nicht
## im Spielstand.
extends Node

const TALK := [
	["Keeper... will the dark ever end?", ["It will.", "Not while I live.", "Back to work."]],
	["I heard the dead whisper last night. Tell me it was a dream.", ["Only a dream.", "Keep your lantern lit.", "Back to work."]],
	["My hands still shake since the last siege.", ["You stood your ground.", "So do mine.", "Then work until they stop."]],
	["The children ask what lies beyond the wall. What do I tell them?", ["Fields, once.", "Nothing that loves them.", "Tell them to sleep."]],
]

var asker: Node3D = null
var plea := {}                     # {key, text, thought, answers: [[Text, Wirkung]]}
var arrived := false               # steht vor dem Helden – die Karte ist offen
var promises: Array = []           # {who, kind "house"/"errand", good, left, until}
var _cool := 90.0                  # s bis zur nächsten Bitte
var _t := 0.0
var _asked := {}                   # key -> Tag (dieselbe Bitte nicht gleich wieder)
var _focus_back := {}              # Vorrang aus einer Warnung: Fokus -> alter Wert (am nächsten Morgen zurück)
var _focus_day := -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func _fort() -> Node3D:
	return get_parent()


func step(dt: float) -> void:
	var f := _fort()
	if _focus_day >= 0 and f.day > _focus_day:
		for k in _focus_back:
			f.set_focus(k, _focus_back[k])
		_focus_back.clear()
		_focus_day = -1
	_check_promises()
	if asker != null:
		_t += dt
		if not is_instance_valid(asker) or not asker.is_alive() or not _hero_free() \
				or _t > (Config.plea_wait if arrived else Config.plea_walk):
			_end("ignored" if arrived else "")
		return
	_cool -= dt
	if _cool > 0.0 or not _hero_free():
		return
	_cool = 5.0   # nichts Passendes: gleich wieder schauen
	var p := _pick()
	if p.is_empty():
		return
	asker = p["who"]
	plea = p
	arrived = false
	_t = 0.0
	_asked[p["key"]] = f.day
	asker.start_plea(p["thought"])


func _hero() -> Node3D:
	return get_tree().get_first_node_in_group("player")


## Held tagsüber im Dorf, keine Belagerung, kein Gegner in der Nähe?
func _hero_free() -> bool:
	var h := _hero()
	var f := _fort()
	if h == null or not h.is_alive() or f.phase() == "night" or f.bell_on:
		return false
	var p: Vector3 = h.global_position
	if not Hex.is_inside(p) or p.z < Hex.WALL_IN:
		return false
	var sg := get_tree().get_first_node_in_group("siege")
	if sg and sg.get("active"):
		return false
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.global_position.distance_to(p) < Config.plea_enemy_range:
			return false
	return true


## Wer bittet worum? Höchste Punkte gewinnen (plus etwas Zufall). Nur Erwachsene in Config.plea_range um den Held.
func _pick() -> Dictionary:
	var f := _fort()
	var hp: Vector3 = _hero().global_position
	var near: Array = f.residents.filter(func(r): return _can_ask(r, hp))
	if near.is_empty():
		return {}
	var best := {}
	var top := 0.0
	var opts := []
	var c: Node = f.council
	var e: Node3D = c.elder()
	if c.mode == c.Mode.SUGGEST and not c.proposal.is_empty() and near.has(e):
		opts.append([1.0, e, c.proposal["key"], "%s\n%s" % [c.proposal["why"], c.proposal["ask"]],
				"The council has a plan. The Keeper should hear it.", [["Yes", "council_yes"], ["Not now", "council_no"]]])
	var wise: Array = near.duplicate()
	wise.sort_custom(func(a, b): return a.wits > b.wits)
	if wise[0].wits >= 3:
		if f.wood_seconds_left() < Config.day_length - f.day_time + Config.duty_fire_margin:
			opts.append([0.85, wise[0], "warn_wood", "The fire won't last the night, Keeper. Let wood come first today.",
					"Someone has to tell the Keeper about the fire.", [["Wood first", "focus:holz"], ["We'll manage", "no"]]])
		elif f.food_days() < Config.duty_food_days * 0.75:
			opts.append([0.8, wise[0], "warn_food", "The stores are nearly empty. Let food come first today, Keeper.",
					"Someone has to tell the Keeper about the stores.", [["Food first", "focus:nahrung"], ["We'll manage", "no"]]])
	for r in near:
		if r.grief > 0.0 and r.mourns != "":
			opts.append([0.6, r, "grief:" + r.res_name, "Say a word for %s, Keeper. No one else will." % r.mourns,
					"I can't carry this alone.", [["Speak for the dead", "comfort"], ["Not now", "no"]]])
		elif r.bond_kind == "Partner" and r.house == null and not _promised(r, "house"):
			opts.append([0.5, r, "house:" + r.res_name, "%s and I sleep in the ash by the fire. Give us a roof of our own, Keeper." % r.bond_name,
					"We need a roof of our own.", [["I'll see to it", "promise_house"], ["Not now", "no"]]])
		else:
			opts.append([0.2 + 0.08 * (3 - r.wits), r, "talk:" + r.res_name, "", "I want to ask the Keeper something.", []])
	var need := _errand_need()
	if not need.is_empty() and not promises.any(func(x): return x["kind"] == "errand"):
		var r2: Node3D = near[_rng.randi() % near.size()]
		opts.append([0.45, r2, "errand:" + need[0], need[1], "We're short. Maybe the Keeper can help.",
				[["I'll bring it", "errand:%s:%d" % [need[0], need[2]]], ["Not now", "no"]]])
	for o in opts:
		if _asked.get(o[2], -9) >= f.day - 1:
			continue
		var v: float = o[0] + _rng.randf() * 0.15
		if v > top:
			top = v
			best = {"who": o[1], "key": o[2], "text": o[3], "thought": o[4], "answers": o[5]}
	if best.get("key", "").begins_with("talk:"):
		var t: Array = TALK[_rng.randi() % TALK.size()]
		best["text"] = t[0]
		best["answers"] = [[t[1][0], "talk_warm"], [t[1][1], "talk_grim"], [t[1][2], "talk_cold"]]
	return best


## Kann r gerade zum Held gehen (erwachsen, im Dorf, frei oder bei der Arbeit, nicht beim Essen/Schlafen/Tragen)?
func _can_ask(r: Node3D, hp: Vector3) -> bool:
	return not r.is_child() and r.is_alive() and not r.porter and not r.is_exposed() and r.state in [0, 9] \
			and not r._act in ["eat", "sleep"] and not r._duty_busy() and not r.on_break \
			and r.global_position.distance_to(hp) < Config.plea_range


## Was könnte der Held von draußen holen? [Gut, Satz, Menge] oder [].
func _errand_need() -> Array:
	var f := _fort()
	if f.stone < Config.plea_errand * 1.5:
		return ["stone", "We have no stone left for the walls. Bring %d from the cliffs, Keeper?" % Config.plea_errand, Config.plea_errand]
	if f.wood_seconds_left() < Config.day_length * 1.5:
		return ["wood", "The woodpile is low. Could you bring %d from the forest, Keeper?" % Config.plea_errand, Config.plea_errand]
	if f.food_days() < 2.5:
		return ["food", "There's little left to eat. Bring %d from outside, Keeper?" % Config.plea_errand, Config.plea_errand]
	return []


func _promised(r: Node3D, kind: String) -> bool:
	return promises.any(func(x): return x["who"] == r and x["kind"] == kind)


## Der Bewohner steht vor dem Held: jetzt die Karte.
func on_arrived() -> void:
	if arrived or asker == null:
		return
	arrived = true
	_t = 0.0
	asker.shout("Keeper!")
	Sfx.play_at("pickup", asker.global_position, -8.0, 0.1)


## Für ui/request_card.gd (über fortress.current_request).
func request() -> Dictionary:
	if not arrived or asker == null or not is_instance_valid(asker):
		return {}
	var f := _fort()
	var who: String = asker.res_name + (", elder of the village" if asker.res_name == f.council.elder_name else "")
	var ans := []
	for a in plea["answers"]:
		ans.append([a[0], answer.bind(a[1])])
	return {"key": plea["key"], "who": who, "text": "\"%s\"" % plea["text"], "answers": ans}


func answer(what: String) -> void:
	if asker == null or not is_instance_valid(asker):
		_end("")
		return
	var f := _fort()
	var r := asker
	match what:
		"council_yes":
			f.council.accept()
			r.keeper_bond(2.0, 3.0)
		"council_no":
			f.council.decline()
		"comfort":
			r.grief *= 0.5
			r.keeper_bond(Config.plea_mood, Config.plea_loyalty)
			r.thought = "The Keeper spoke for %s. It helped." % r.mourns
		"promise_house":
			promises.append({"who": r, "kind": "house", "until": f.day + 2})
			r.thought = "The Keeper promised us a roof."
		"talk_warm":
			r.keeper_bond(3.0, 2.0)
		"talk_grim":
			r.keeper_bond(-1.0, 4.0)
		"talk_cold":
			r.keeper_bond(-3.0, -2.0)
		"no":
			r.keeper_bond(-1.0, -1.0)
		_:
			if what.begins_with("focus:"):
				var k := what.substr(6)
				if not _focus_back.has(k):
					_focus_back[k] = f.focus[k]
				f.set_focus(k, 1.0)
				_focus_day = f.day
				r.keeper_bond(2.0, 3.0)
				f.message.emit("%s: \"%s comes first today.\"" % [r.res_name, "Wood" if k == "holz" else "Food"])
			elif what.begins_with("errand:"):
				var p := what.split(":")
				promises.append({"who": r, "kind": "errand", "good": p[1], "left": int(p[2]), "until": f.day + 2})
				r.thought = "The Keeper will bring %s %s." % [p[2], p[1]]
	_end("answered")


func _end(how: String) -> void:
	if how == "ignored" and is_instance_valid(asker):
		asker.keeper_bond(-2.0, -2.0)
		asker.thought = "The Keeper didn't even look at me."
	if is_instance_valid(asker):
		asker.end_plea()
	asker = null
	plea = {}
	arrived = false
	_cool = _rng.randf_range(Config.plea_interval, Config.plea_interval * 1.5)


## Der Held hat etwas ins Lager gebracht (Abladen oder an einen Träger übergeben): zählt für einen Botengang.
func hero_brought(kind: String, n: int) -> void:
	for p in promises:
		if p["kind"] == "errand" and p["good"] == kind and n > 0:
			p["left"] -= n


## Versprechen gehalten (Haus da, Botengang erledigt) oder gebrochen (Frist um)?
func _check_promises() -> void:
	var f := _fort()
	for p in promises.duplicate():
		var r: Node3D = p["who"]
		if not is_instance_valid(r) or not r.is_alive():
			promises.erase(p)
			continue
		var kept: bool = r.house != null if p["kind"] == "house" else p["left"] <= 0
		if kept:
			r.keeper_bond(Config.plea_mood, Config.plea_loyalty)
			r.thought = "The Keeper kept their word."
			f.message.emit("%s: \"You kept your word, Keeper.\"" % r.res_name)
			promises.erase(p)
		elif f.day > p["until"]:
			r.keeper_bond(-Config.plea_mood * 0.5, -Config.plea_loyalty * 0.75)
			r.thought = "Promises are cheap behind these walls."
			f.message.emit("%s waited in vain for the Keeper." % r.res_name)
			promises.erase(p)
