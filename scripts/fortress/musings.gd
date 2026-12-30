## Sprüche über den Köpfen (30.12.): Wer gerade etwas auf dem Herzen hat und im Bild steht, sagt einen Satz – höchstens
## einer gleichzeitig, danach Ruhe (Config.musing_pause). Gebaut aus MusingData: eine Tatsache aus seiner echten
## Erinnerung oder seinem Zustand + eine Reaktion nach Charakter. Was in diesem Lauf schon gesagt wurde, kommt nicht wieder.
## fort = die Festung.
class_name Musings
extends RefCounted

const REST := 70   # so viele andere Bausteine (rund 40 Sprüche) liegen zwischen zwei gleichen
const NUMBERS := ["", "", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]

var said := {}                     # ganze Sätze dieses Laufs (hash)
var used := {}                     # Baustein (hash) → laufende Nummer der letzten Verwendung
var _n := 0
var _cool := 20.0
var _last := []                    # die letzten drei Anlässe: Was gerade dran war, tritt zurück
var _mood_told := {}               # "Name|Zustand" → Tag
var _rng := RandomNumberGenerator.new()

var fort: Fortress


func _init(host: Fortress) -> void:
	fort = host
	_rng.randomize()


func step(dt: float) -> void:
	_cool -= dt
	if _cool > 0.0 or not _quiet():
		return
	var best: Resident = null
	var why := {}
	var top := 0.0
	for r in fort.residents:
		if not _seen(r):
			continue
		if r._act == "comfort" and r.state == Resident.State.LIFE:
			return   # gleich spricht der Tröstende
		var a := _reason(r)
		if a.is_empty():
			continue
		var v: float = a["v"] + _rng.randf() * 0.3 - 0.35 * _last.count(a["kind"])
		if v > top:
			top = v
			best = r
			why = a
	if best == null:
		return
	if why.has("m"):
		why["m"]["told"] = fort.day
	else:
		_mood_told[best.res_name + "|" + why["kind"]] = fort.day
	say(best, why["kind"], why.get("m", {}))


## Lässt r etwas zum Anlass kind sagen (m = Erinnerung oder {"who": Name}). Nur, wenn man ihn sieht und Ruhe war.
func say(r: Resident, kind: String, m := {}) -> bool:
	if _cool > 0.0 or not _quiet() or not _seen(r):
		return false
	var t := compose(r, kind, m)
	if t == "":
		return false
	r.shout(t)
	_last.append(kind)
	if _last.size() > 3:
		_last.pop_front()
	_cool = _rng.randf_range(Config.musing_pause, Config.musing_pause * 1.8)
	return true


## Kein Kampf, keine offene Bitte, der Hüter lebt und ist nicht unter Tage?
func _quiet() -> bool:
	var h := fort.get_tree().get_first_node_in_group("player") as Node3D
	if h == null or not h.is_alive() or Lights.below or fort.under_siege() or fort.defense.bell_on or fort.pleas.arrived:
		return false
	for e in fort.get_tree().get_nodes_in_group("enemies"):
		if e.global_position.distance_to(h.global_position) < Config.plea_enemy_range:
			return false
	return true


func _seen(r: Resident) -> bool:
	if r.is_child() or r._lying or r.sick > 0.0 or not r.is_alive() or r._fleeing:
		return false
	var h := fort.get_tree().get_first_node_in_group("player") as Node3D
	var cam := fort.get_viewport().get_camera_3d()
	return h.global_position.distance_to(r.global_position) < Config.musing_range \
			and cam != null and cam.is_position_in_frustum(r.global_position + Vector3(0, 3.0, 0))


## Was hat r gerade auf dem Herzen? {kind, v = Dringlichkeit, m = Erinnerung}, leer = nichts.
func _reason(r: Resident) -> Dictionary:
	var out := {}
	for m in r.mind.memories:
		if m["told"] == 0 or (m["w"] > 0.6 and fort.day - m["told"] >= Config.musing_again):
			var v: float = m["w"] * (1.0 if m["told"] == 0 else 0.6)
			if v > out.get("v", 0.0):
				out = {"kind": m["kind"], "v": v, "m": m}
	var i := r.mind
	var state := ""
	if i.numb_to_pain():
		return out
	if i._debt > 8.0 and i.drive < 45.0:
		state = "crash"
	elif i.stress > 45.0:
		state = "stress"
	elif i.drive < 32.0:
		state = "empty"
	elif fort.phase() == "free" and (i.stress > 20.0 or r.has_trait("aengstlich")):
		state = "dusk"
	elif i.at_peace() and fort.phase() == "free":
		state = "peace"
	elif i.drive > Config.driven_at:
		state = "driven"
	if state != "" and fort.day - _mood_told.get(r.res_name + "|" + state, -9) >= Config.musing_again \
			and out.get("v", 0.0) < 0.55:
		out = {"kind": state, "v": 0.55}
	return out


func compose(r: Resident, kind: String, m := {}) -> String:
	var set: Dictionary = MusingData.LINES[kind]
	var who: String = m.get("who", "")
	var d: int = fort.day - int(m.get("day", fort.day))
	var fits := func(x): return _true(x, r, who, d) and _n - used.get(hash(x), -999) > REST   # was neulich erst zu hören war, ruht
	var facts: Array = set["fact"].filter(fits)
	var common: Array = set["all"].filter(fits)
	var voice := ""
	for t in r.traits:
		if MusingData.VOICE.has(t):
			voice = MusingData.VOICE[t]
			break
	var own: Array = set.get(voice, []).filter(fits)
	if facts.is_empty() and (not m.is_empty() or common.is_empty()):
		return ""   # lieber schweigen als sich wiederholen
	for i in 12:
		var x := _rng.randf()
		var parts := []
		if (x > 0.2 or facts.is_empty()) and not (own.is_empty() and common.is_empty()):
			parts.append(_pick(own if common.is_empty() or (not own.is_empty() and _rng.randf() < 0.65) else common))
		if not facts.is_empty() and (x < 0.85 or not m.is_empty()):   # über Erlebtes nie ohne die Tatsache
			parts.push_front(_pick(facts))
		var text: String = "\n".join(parts).format({"n": who, "p": m.get("place", "gate")})
		text = _nights(text, d)
		if not said.has(hash(text)):
			said[hash(text)] = true
			return text
	return ""   # zu diesem Anlass ist alles gesagt


## Stimmt der Satz gerade?
func _true(line: String, r: Resident, who: String, d: int) -> bool:
	if ("{d}" in line and (d < 2 or d >= NUMBERS.size())) or ("{n}" in line and who == ""):
		return false
	match line.get_slice("|", 1) if "|" in line else "":
		"fresh": return d <= 1
		"old": return d >= 2
		"grave": return fort.life.grave_of(who) != Vector3.INF and not fort.life.restless.has(who)
		"nograve": return fort.life.restless.has(who)
		"house": return r.house != null
		"job": return r.job != null
		"small":
			var c := fort.find_resident(who)
			return c != null and c.is_child()
		"rested": return r.sleep_q >= 0.85
		"tired": return r.sleep_q >= 0.0 and r.sleep_q < 0.65
	return true


## Den Baustein, der am längsten nicht dran war.
func _pick(list: Array) -> String:
	var best: String = list[0]
	var top := INF
	for x in list:
		var v: float = used.get(hash(x), -1) + _rng.randf() * 0.5
		if v < top:
			top = v
			best = x
	_n += 1
	used[hash(best)] = _n
	return best.get_slice("|", 0)


func _nights(text: String, d: int) -> String:
	if not "{d}" in text:
		return text
	return text.replace("{d}", NUMBERS[d] if text.begins_with("{d}") else NUMBERS[d].to_lower())


func save_data() -> Array:
	var order := used.keys()
	order.sort_custom(func(a, b): return used[a] < used[b])
	return [said.keys(), order]


func load_data(d: Array) -> void:
	if d.size() < 2:
		return
	for h in d[0]:
		said[int(h)] = true
	for h in d[1]:
		_n += 1
		used[int(h)] = _n


## Wo ist das? Ein Wort, das hinter „by the“ passt.
func place_at(p: Vector3) -> String:
	if p.z < Hex.WALL_IN:
		return "gate" if p.distance_to(Resident.GATE_OUT) < 14.0 else "woods"
	var best := "wall"
	var bd := 9.0
	for b in fort.buildings:
		if b.built and b.global_position.distance_to(p) < bd:
			bd = b.global_position.distance_to(p)
			best = BuildingData.NAMES.get(b.kind, "wall").to_lower()
	if p.distance_to(fort.FIRE_POS) < minf(bd, 7.0):
		return "fire"
	return "gate" if p.distance_to(Resident.GATE_IN) < minf(bd, 6.0) else best
