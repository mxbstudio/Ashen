## Dorfrat (19.12., Entwurf „Denkende Bewohner“ Schritt 3): Alle Config.council_interval s nimmt er den größten Engpass
## aus dem Dorfgedächtnis (fortress.ledger) und geht die Kette rückwärts – Essen fehlt, Getreide ist da → die Küche ist
## zu klein; Getreide fehlt → Farm; Holz fehlt → Holzfäller; alle Betten belegt → Wohnhaus. Daraus wird ein Vorschlag:
## ein Gebäude ausbauen, vergrößern (Geschoss, Flügel) oder neu bauen (mit Bauplatz-Wertung). 24.12. (Max): Er entscheidet auch über das Tor – die
## erste Verstärkung von sich aus, die zweite ab Config.council_gate_day, sonst, wenn das Tor in der letzten Belagerung
## unter die Hälfte fiel (dann vor allem anderen) – und baut
## dafür, was die Stufe braucht (Zimmerei, Steinbruch, Köhlerei, Mine, Werkstatt). Sprecher ist der Vorsteher, der klügste Erwachsene.
## Vorsteher wird nur, wer Klugheit ≥ Config.council_wits hat (23.12., Max). Gibt es keinen, ruht der Rat (Meldung und
## Hinweis im Lager-Menü), bis ein kluger Neuankömmling oder ein erwachsenes Kind da ist.
## Schalter (Lager-Menü, Spielstand): Aus · Vorschläge (Standard, Max) · Selbst (baut, sobald das Material reicht).
extends Node

enum Mode { OFF, SUGGEST, SELF }
const MODE_NAMES := ["Off", "Suggestions", "Acts alone"]

const FIRST := [["kitchen", "There is grain, and no one can eat it raw. We need a fire to cook on."],
	["woodcutter", "The fire ate through the woodpile overnight. Someone has to cut more, every day."]]

var mode := Mode.SUGGEST
var proposal := {}                 # {key, kind, b (Ausbau, mit up: Geschoss oder Flügel bei pos) oder pos (Neubau), why, ask}
var clearing := {}                 # beschlossener Neubau {kind, pos, faces, day}, auf dessen Platz erst Bäume fallen müssen
var elder_name := ""               # Vorsteher
var _declined := {}                # key -> Tag, an dem er abgelehnt wurde (erst am übernächsten Tag wieder)
var _vacant := false                # es gab beim letzten Blick keinen klugen Bewohner
var _t: float = Config.council_interval   # gleich beim ersten Schritt schauen
var _marker: Node3D


func _fort() -> Node3D:
	return get_parent()


func step(dt: float) -> void:
	_t += dt
	if _t < Config.council_interval:
		return
	_t = 0.0
	_update_elder()
	_clear_step()
	var p := {} if mode == Mode.OFF or elder_name == "" else _plan()
	if mode == Mode.SELF and not p.is_empty():
		_carry_out(p, true)
		p = {}
	if p.get("key", "") != proposal.get("key", ""):
		proposal = p
		_show_marker()


func elder() -> Node3D:
	return _fort().find_resident(elder_name) if elder_name != "" else null


## Der klügste Erwachsene spricht für das Dorf (bei Gleichstand der Ältere), wenn er klug genug ist. Stirbt er, merkt
## man das.
func _update_elder() -> void:
	var best: Node3D = null
	for r in _fort().residents:
		if r.is_child() or not r.is_alive() or r.wits < Config.council_wits:
			continue
		if best == null or r.wits > best.wits or (r.wits == best.wits and r.age > best.age):
			best = r
	var old := elder_name
	elder_name = best.res_name if best else ""
	if best == null and old != "":
		_fort().message.emit("%s is gone. No one left is wise enough to lead the council." % old)
	elif best and _vacant:
		_fort().message.emit("%s is wise enough to lead the council. It sits again." % elder_name)
	elif best and old != "" and elder_name != old and _fort().find_resident(old) == null:
		_fort().message.emit("%s is gone. %s speaks for the village now." % [old, elder_name])
	_vacant = best == null


## Die Engpass-Kette. {} = nichts zu tun (oder es geht gerade nicht: Material fehlt, Baustelle läuft schon).
func _plan() -> Dictionary:
	var f := _fort()
	var l: RefCounted = f.ledger
	if not f.construction.sites().is_empty() or not clearing.is_empty():
		return {}
	for s in FIRST:   # 31.12.: die ersten Schritte sagt das Dorf, nicht eine Meldung beim Start
		if not f.has_built(s[0]):
			var p := _new(s[0], s[1])
			if not p.is_empty():
				return p
	if not l.ready():
		return {}
	if f.defense.gate_level() > 1:   # ein schwaches Tor geht vor allem anderen
		var g2 := _gate()
		if not g2.is_empty():
			return g2
	var eat: float = l.per_day_out("food")
	if l.net("food") < 0.0:
		if f.amount("getreide") >= f.residents.size() * 0.5:   # Getreide ist da: der Topf ist zu klein (sonst warten)
			return _grow("kitchen", "There's grain in the stores, but the pot gives only %d porridge a day. We eat %d."
					% [roundi(l.per_day_in("brei")), roundi(eat)])
		var p2 := _grow("farm", "We eat %d a day and bring in %d. The fields must grow." % [roundi(eat), roundi(l.per_day_in("food"))])
		if not p2.is_empty():
			return p2
		return _grow("gatherer", "We eat %d a day and bring in %d. We need more hands in the grove." % [roundi(eat),
				roundi(l.per_day_in("food"))])
	# Holz: nur wenn der Vorrat schwindet (Bauen kostet auch Holz – das allein ist kein Engpass)
	if not Run.treeless() and l.net("holz") < 0.0 and f.wood_seconds_left() < Config.day_length * 2.0:
		return _grow("woodcutter", "We burn %d wood a day and bring in %d. The fire will starve before we do." % [
				roundi(l.per_day_out("holz")), roundi(l.per_day_in("holz"))])
	# Die erste Verstärkung ist billig und rettet die frühen Nächte: vor neuen Häusern, sobald gekocht wird
	if f.defense.gate_level() == 1 and f.has_built("kitchen"):
		var g := _gate()
		if not g.is_empty():
			return g
	# 26.12.: drei Werkstätten laufen weit bis zum nächsten Lager – ein Vorratslager zwischen sie
	if not f.has_built("storehouse") and _far_shops().size() >= 3:
		var s := _new("storehouse", "Half the day we carry things across the village. We need a storehouse out there.")
		if not s.is_empty():
			return s
	# 26.12.: Eisen von Gegnern liegt da, und niemand kann es schmieden
	if f.amount("eisen") >= Config.council_iron and not f._has_built("smithy"):
		var i := _grow("workshop" if f.has_built("charcoal") else "charcoal",
				"Iron lies in our stores and no one can work it. We need coal and a smithy.")
		if not i.is_empty():
			return i
	# 30.12.: Erz stapelt sich – es fehlt der Rennofen (Mine Stufe 2) oder die Köhlerei, die mit ihm mithält
	var mine: int = f._level_of("mine")
	var pit: int = f._level_of("charcoal")
	if f.amount("eisenerz") >= Config.ore_stock and mine > 0 and (mine < 2 or pit < mine):
		var o := _grow("mine" if mine < 2 and pit > 0 else "charcoal", "Iron ore lies in heaps and no iron comes of it. We need %s."
				% ("a bloomery at the mine" if mine < 2 and pit > 0 else "more charcoal"))
		if not o.is_empty():
			return o
	# Getreide stapelt sich, aber der Topf schafft zu wenig
	if f.amount("getreide") >= f.residents.size() * 2.0 and l.per_day_in("brei") < f.residents.size() * 0.8:
		return _grow("kitchen", "There's grain for weeks, but the pot gives only %d porridge a day. We are %d." % [
				roundi(l.per_day_in("brei")), f.residents.size()])
	if not f.has_room() and l.net("food") > 0.0:
		var p3 := _grow("house", "Every bed is taken. There is food for more of us, but no roof.")
		if not p3.is_empty():
			return p3
	return _gate()


## Soll das Tor stärker werden? Die erste Verstärkung immer, die zweite ab council_gate_day, sonst, wenn es knapp wurde.
func wants_gate() -> bool:
	var gate: Node3D = _fort().defense.gate_node()
	return gate != null and gate.level < gate.MAX_LEVEL and (gate.level == 1 or gate.low < 0.5 \
			or gate.level == 2 and _fort().day >= Config.council_gate_day)


## Diese Ware liegt fürs Tor zurück (Schmiede und Rennofen fangen damit nichts Neues an)?
func saves(good: String) -> bool:
	return mode != Mode.OFF and elder_name != "" and wants_gate() \
			and _fort().defense.GATE_COSTS[_fort().defense.gate_level() + 1].has(good)


## Die nächste Torstufe – oder was ihr noch fehlt: erst das Gebäude, dann das Material.
func _gate() -> Dictionary:
	var f := _fort()
	if not wants_gate():
		return {}
	var gate: Node3D = f.defense.gate_node()
	var why := "The gate nearly gave way last night. It must be stronger before they return." if gate.low < 0.5 \
			else "That gate is only wood. It won't hold what is coming."
	var next: int = gate.level + 1
	var need: String = f.defense.GATE_NEEDS[next]
	for n in [["charcoal", 1], ["workshop", 2], ["mine", 2]] if need == "smithy" else [[need, 1]]:   # Schmiede = Werkstatt ab Stufe 2; die Mine liefert ihr Eisen nach
		if f._level_of(n[0]) < n[1]:
			var p := _grow(n[0], why)
			if not p.is_empty():
				p["why"] += " First we need this: %s." % BuildingData.NAMES[p["kind"]]
			return p
	var miss: Dictionary = f.cost_missing(f.defense.GATE_COSTS[next], true)
	if not miss.is_empty():
		return _lack("gatework", miss)
	var key := "gate:%d" % next
	if _declined.get(key, -9) >= f.day - 1:
		return {}
	return {"key": key, "kind": "gatework", "pos": f.defense.GATEWORK_POS, "why": why,
			"ask": "Reinforce the gate: %s (%s)?" % [gate.level_name(next), BuildingData.cost_text(f.defense.GATE_COSTS[next])]}


## Diese Art ausbauen (wenn ein Gebäude es kann) oder neu bauen (bester freier Bauplatz). {} = geht gerade nicht:
## Material fehlt (dann wartet der Rat, statt etwas anderes zu bauen) oder ein vorhandenes ist noch nicht voll besetzt.
func _grow(kind: String, why: String) -> Dictionary:
	var f := _fort()
	for b in f.buildings:
		if b.kind != kind or not b.built:
			continue
		if b.needs_worker() and (b.wanted_workers() if b.resting else b.workers.size()) < b.capacity():
			return {}   # erst die vorhandenen Plätze besetzen
		if not f.construction.can_build(b):
			if b.can_improve() and f.construction.improve_blocker(b) == f.missing_text(f.construction.improve_cost(b)):
				return _lack(kind, f.cost_missing(f.construction.improve_cost(b)))   # Ausbau geht, sobald das Material da ist
			if b.can_grow():
				return _enlarge(b, why)
			continue
		var key := "up:%s:%d" % [b.name, b.level]
		if _declined.get(key, -9) >= f.day - 1:
			return {}
		var nm: String = BuildingData.NAMES[kind]
		return {"key": key, "kind": kind, "b": b, "why": why,
				"ask": "Upgrade: %s (%s)?" % [nm, f.construction.improve_cost_text(b)]}
	return _new(kind, why)


## Ein ausgebauter Betrieb wächst weiter: abwechselnd ein Flügel (wo Platz ist) und ein Geschoss.
func _enlarge(b: Building, why: String) -> Dictionary:
	var c: Construction = _fort().construction
	var key := "grow:%s:%d" % [b.name, b.grown()]
	if _declined.get(key, -9) >= _fort().day - 1 or b.needs_worker() and _fort().labor.free_count() < Config.wing_jobs:
		return {}   # abgelehnt, oder niemand frei für neue Plätze
	var tall := b.next_floor() != null
	var wide := b.wings.size() < Config.max_wings
	for up in [true, false] if b.wings.size() > b.floor_sum() else [false, true]:
		if not (tall if up else wide):
			continue
		var cost := c.grow_cost(b, up)
		if c.grow_blocker(b, up) != "":
			return _lack(b.kind, _fort().cost_missing(cost))
		var p := {"key": key, "kind": b.kind, "b": b, "up": up, "why": why,
				"ask": "Enlarge: %s, %s (%s)?" % [b.display_name(), "another floor" if up else "a new wing", BuildingData.cost_text(cost)]}
		if not up:
			var at := c.wing_spot(b)
			if at.is_empty():
				continue
			p.merge({"pos": at[0], "faces": at[1]})
		return p
	return {}


## Neues Gebäude dieser Art am besten freien Platz – oder erst das, was es freischaltet bzw. ihm fehlt.
func _new(kind: String, why: String) -> Dictionary:
	var f := _fort()
	var key := "new:" + kind
	if f.construction.taken(kind) or kind == "house" \
			and f.buildings.filter(func(x): return x.kind == kind).size() >= 1 + f.residents.size() / Config.council_per_house:
		return {}   # steht schon, oder genug Häuser für so viele Bewohner
	if _declined.get(key, -9) >= f.day - 1:
		return {}
	if not f.growth.kind_unlocked(kind):
		for group in f.growth.missing_groups(kind):   # erst das, was es freischaltet
			return _grow(group[0], why)
		return {}
	var miss: Dictionary = f.cost_missing(BuildingData.kind_cost(kind), true)
	if not miss.is_empty():
		return _lack(kind, miss)
	var at := best_spot(kind)
	if at.is_empty():
		return {}
	var nm2: String = BuildingData.NAMES[kind]
	var trees := _trees_at(kind, at[0], at[1]).size()
	return {"key": key, "kind": kind, "pos": at[0], "faces": at[1], "why": why,
			"ask": "New building: %s (%s)?" % [nm2, BuildingData.cost_text(BuildingData.kind_cost(kind))]
			+ (" We fell %d tree%s there first." % [trees, "" if trees == 1 else "s"] if trees > 0 else "")}


func _trees_at(kind: String, pos: Vector3, fx: bool) -> Array:
	return get_tree().get_first_node_in_group("forest").trees_on(BuildingData.plot_hexes(kind, pos, fx))


## Bäume auf dem beschlossenen Bauplatz: anzeichnen, bis sie gefällt sind, dann entsteht die Baustelle.
## Geht es dort nicht mehr oder dauert es länger als Config.council_clear_days, gibt er den Platz auf.
func _clear_step() -> void:
	var forest := get_tree().get_first_node_in_group("forest")
	forest.marked = []
	if clearing.is_empty():
		return
	var f := _fort()
	var why: String = f.construction._ground_blocker(clearing["pos"], clearing["kind"], clearing["faces"])
	if mode == Mode.OFF or why != "" and why != Construction.FELL_FIRST or f.day > clearing["day"] + Config.council_clear_days:
		_declined["new:" + clearing["kind"]] = f.day
		clearing = {}
	elif why != "":
		forest.marked = _trees_at(clearing["kind"], clearing["pos"], clearing["faces"])
	elif f.construction.place_blocker(clearing["pos"], clearing["kind"], clearing["faces"]) == "":   # sonst fehlt noch Material
		f.construction.add_site(clearing["kind"], clearing["pos"], clearing["faces"])
		f.message.emit("The trees are down. Construction site: %s" % BuildingData.NAMES[clearing["kind"]])
		clearing = {}
	_show_marker()


## Material fehlt: wartet – außer es fehlt Stein bzw. Bretter und niemand stellt sie her (dann Steinbruch, Zimmerei).
func _lack(kind: String, miss: Dictionary) -> Dictionary:
	for g in [["stein", "quarry", "We need stone to build on, and nobody breaks it."],
			["bretter", "sawmill", "We need planks to build on, and nobody saws them."]]:
		if miss.has(g[0]) and kind != g[1] and not _fort().has_built(g[1]):
			return _grow(g[1], g[2])
	return {}


## Gebäude mit Arbeitern, die weiter als Config.council_store_dist vom nächsten Lager stehen.
func _far_shops() -> Array:
	return _fort().buildings.filter(func(b): return b.built and b.needs_worker() \
			and b.global_position.distance_to(_fort().store_near(b.global_position).global_position) > Config.council_store_dist)


## Gebäude, mit denen eine Art Waren tauscht (26.12.): Mine, Köhlerei und Schmiede kommen so nebeneinander.
func _partners(kind: String) -> Array:
	var extra: Dictionary = {"mine": ["holzkohle"], "workshop": ["eisen", "holzkohle"]}
	var needs := func(k): return BuildingData.kind_inputs(k) + extra.get(k, [])
	var swap := func(a, b): return BuildingData.kind_outputs(a).any(func(g): return g in needs.call(b))
	return _fort().buildings.filter(func(b): return b.kind != kind and (swap.call(b.kind, kind) or swap.call(kind, b.kind)))


## Bauplatz-Wertung: freie Waben im Viertel der Art (60. Chat), nah am Lager und an ihren Partnern, und an einer Straße.
## Ist nirgends ein Platz ohne Bäume frei, der beste mit Bäumen (30.12.). Gibt [Lage, Tür nach +x] zurück, [] = kein Platz.
func best_spot(kind: String) -> Array:
	var f := _fort()
	var d: Array = Construction.district_of(kind)
	var r: Array = d[1] if not d.is_empty() else [-64, -10.5, 40, 74]
	var near := []                    # diese Stellen soll er nah haben
	var store := false                # … und das nächste Lager
	match kind:
		"kitchen", "house", "infirmary": near = [f.FIRE_POS + Vector3(-8, 0, 6)]
		"woodcutter", "gatherer": near = [Zones.center(get_tree(), "hain")]
		"farm": near = [Vector3(-10, 0, 34)]
		"altar", "cemetery": near = [Vector3((r[0] + r[2]) / 2.0, 0, (r[1] + r[3]) / 2.0)]
		"storehouse": near = _far_shops().map(func(b): return b.position)
		_:
			near = _partners(kind).map(func(b): return b.position)
			store = true
	var list: Array = Hex.centers_in(r[0], maxf(r[1], Hex.WALL_IN), r[2], r[3]).filter(
			func(c): return f.construction.hex_owner(c) == null and Construction.core_reason(c) == "")
	# ein neues Vorratslager zählt nur für die, denen es den Weg verkürzt
	var now: Array = near.map(func(p): return p.distance_to(f.store_near(p).position) if kind == "storehouse" else INF)
	var cost := {}
	for c in list:
		cost[c] = 0.6 * minf(Lanes.dist(c.x, c.z), 12.0)
		var way: float = c.distance_to(f.store_near(c).position) if store else 0.0
		for i in near.size():
			way += minf(c.distance_to(near[i]), now[i])
		cost[c] += way / maxi(near.size() + int(store), 1)
	list.sort_custom(func(a, b): return cost[a] < cost[b])
	var wooded := []
	var least := INF
	for c in list.slice(0, 400):
		var at: Array = f.construction.place(kind, c)
		var why2: String = f.construction.place_blocker(at[0], kind, at[1])
		if why2 == "":
			return at
		if why2 == Construction.FELL_FIRST and cost[c] < least:
			var all: float = cost[c] + 2.0 * _trees_at(kind, at[0], at[1]).size()
			if all < least:
				least = all
				wooded = at
	return wooded


## Ja (Tipp auf dem Vorschlag) – oder im Modus „Selbst“ ohne Rückfrage.
func accept() -> void:
	if not proposal.is_empty():
		_carry_out(proposal, false)
	proposal = {}
	_show_marker()


func decline() -> void:
	if not proposal.is_empty():
		_declined[proposal["key"]] = _fort().day
	proposal = {}
	_show_marker()


func _carry_out(p: Dictionary, alone: bool) -> void:
	var f := _fort()
	if p.has("up"):
		if is_instance_valid(p["b"]) and f.construction.grow_blocker(p["b"], p["up"]) == "":
			if p["up"]:
				f.construction.add_floor(p["b"])
			else:
				f.construction.add_wing(p["b"], p["pos"], p["faces"])
	elif p.has("b"):
		if not is_instance_valid(p["b"]) or not f.construction.can_build(p["b"]):
			return
		f.construction.build(p["b"])
	elif p["kind"] == "gatework":
		f.defense.start_gate_upgrade()   # meldet sich selbst
	else:
		var why: String = f.construction.place_blocker(p["pos"], p["kind"], p["faces"])
		if why == Construction.FELL_FIRST:
			clearing = {"kind": p["kind"], "pos": p["pos"], "faces": p["faces"], "day": f.day}
			f.message.emit("The council clears a building site: %s. Trees there are felled first." % BuildingData.NAMES[p["kind"]])
			_clear_step()
		if why != "":
			return
		f.construction.add_site(p["kind"], p["pos"], p["faces"])
		f.message.emit("%s has marked out a building site: %s." % [elder_name, BuildingData.NAMES[p["kind"]]] if alone
				else "Construction site: %s" % BuildingData.NAMES[p["kind"]])


## Blasse Markierung am vorgeschlagenen Bauplatz bzw. über dem Gebäude, das ausgebaut werden soll.
func _show_marker() -> void:
	if _marker == null:
		_marker = Node3D.new()
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 2.2
		cm.bottom_radius = 2.2
		cm.height = 0.04
		cm.radial_segments = 6
		m.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.95, 0.75, 0.4, 0.22)
		m.material_override = mat
		m.position.y = 0.06
		_marker.add_child(m)
		var lb := Label3D.new()
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.font_size = 64
		lb.outline_size = 16
		lb.modulate = Color(1, 0.85, 0.6, 0.85)
		lb.position.y = 2.6
		_marker.add_child(lb)
		_fort().add_child(_marker)
	var p := proposal if clearing.is_empty() else clearing
	_marker.visible = not p.is_empty()
	if p.is_empty():
		return
	_marker.global_position = p["pos"] if p.has("pos") else p["b"].global_position
	(_marker.get_child(1) as Label3D).text = "Council: " + BuildingData.NAMES[p["kind"]] + ("?" if clearing.is_empty() else ", felling trees")


func save_data() -> Dictionary:
	var c := clearing.duplicate()
	if not c.is_empty():
		c["pos"] = [c["pos"].x, c["pos"].z]
	return {"mode": mode, "clearing": c}


func load_data(d: Dictionary) -> void:
	mode = int(d.get("mode", Mode.SUGGEST)) as Mode
	clearing = d.get("clearing", {}).duplicate()
	if not clearing.is_empty():
		clearing["pos"] = Vector3(clearing["pos"][0], 0, clearing["pos"][1])
	elder_name = ""   # die Bewohner sind neu geladen: gleich neu bestimmen, ohne Meldung
	_vacant = false
	_t = Config.council_interval
