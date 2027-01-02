## Transport im Dorf (aus fortress.gd ausgelagert, 20.12.): Platz im Lager, Transportaufträge, wer trägt,
## direkt zum Abnehmer, Träger des Helden. fort = die Festung.
class_name Transport
extends RefCounted

## Waren mit eigener Lagergrenze (fortress.good_cap).
const WARES := ["bretter", "holzkohle", "eisenerz", "eisen", "stoff", "haeute", "leder", "heilkraeuter"]

var fort: Fortress   # die Festung


func _init(host: Fortress) -> void:
	fort = host


# --- Träger (Etappe 3 der Mauer) -----------------------------------------------------

## Passt noch etwas von diesem Gut ins Lager?
func room_for(id: String) -> float:
	match id:
		"holz": return fort.wood_cap() - fort.wood
		"stein": return fort.stone_cap() - fort.stone
		"getreide": return fort.grain_cap() - fort.amount(id)
	if id in WARES:
		return fort.good_cap() - fort.amount(id)
	if Goods.is_food(id):
		return fort.food_cap() - fort.food
	return 9999.0


## Einmal pro Sekunde: Was muss getragen werden? Die wichtigsten Aufträge zuerst (wer trägt: _find_carrier).
func _transport_step() -> void:
	for r in fort.residents:
		if r.haul.has_carry_job() and not r.haul.is_carrying():
			r.haul.drop_carry()            # Auftrag wurde unterbrochen (z. B. Belagerung): Reservierungen freigeben
	_porter_step()
	# 18.12.: auch nachts – dann trägt nur, wer Arbeitszeit hat (Nachtarbeit, Nachtschicht; siehe can_carry)
	if not fort.residents.any(func(r): return r.on_shift()):
		return
	var reqs := transport_requests()
	for q in reqs:
		var carrier := _find_carrier(q)
		if carrier == null:
			continue
		carrier.haul.start_carry(q)
	if fort.phase() == "work":
		fort.construction._builder_step()


# --- Träger des Helden (18.12., Max) ------------------------------------------------------------------------------
var porters_wanted := 0            # Knopf „Porters“ (ui/gather_button.gd), im Spielstand


## Wie viele Träger folgen gerade (oder bringen gerade etwas weg)?
func porters_on() -> int:
	return fort.residents.filter(func(r): return r.haul.porter).size()


## Einmal pro Sekunde: so viele freie Bewohner zu Trägern machen, wie gewünscht (die dem Helden nächsten zuerst).
func _porter_step() -> void:
	var have := fort.residents.filter(func(r): return r.haul.porter)
	for r in have:
		if r.job != null or r.is_child():
			r.haul.release_porter()   # hat Arbeit bekommen
	have = fort.residents.filter(func(r): return r.haul.porter)
	while have.size() > porters_wanted:
		have.pop_back().haul.release_porter()
	var p := fort.get_tree().get_first_node_in_group("player") as Node3D
	while have.size() < porters_wanted and p != null and not Lights.below:
		var best: Node3D = null
		for r in fort.residents:
			if r.is_free() and r.haul.can_carry() and not r.has_zone_job() \
					and (best == null or r.global_position.distance_squared_to(p.global_position)
						< best.global_position.distance_squared_to(p.global_position)):
				best = r
		if best == null:
			return
		best.haul.porter = true
		have.append(best)
		if best.cargo == 0 and best.state in [Resident.State.HOME, Resident.State.LIFE] and fort.phase() != "night":
			if best.state == Resident.State.LIFE:
				best.routine._end_life()
			best.haul.start_follow()   # 19.12. (Max): kommt sofort


## Alle offenen Transportaufträge, wichtigste zuerst.
## n = was ein Träger mitnimmt.
## Auftrag: {from: Gebäude oder Lagerplatz, to: …, good, n, prio}
func transport_requests() -> Array:
	var reqs := []
	var fire_low := fort.wood_seconds_left() < 180.0
	var food_low := fort.food < fort.residents.size() * 2.0
	# 16.12. (Max: nichts soll lange herumliegen): kurz vor Feierabend bringen die Arbeiter auch halbe Ladungen weg
	var tidy := fort.phase_left() < Config.carry_tidy_seconds
	# was die Baustellen nehmen dürfen (ohne das, was Träger gerade schon am Lagerplatz abholen wollen)
	var budget := {"holz": 0.0 if fire_low else float(fort.spendable("wood")) - _pending_pickup("holz")}
	# Nachbarn beliefern sich direkt (Wunsch Max): liegt ein Abnehmer nah genug, geht die Ware gleich dorthin
	var near := _near_requests(fire_low)
	var near_out: Dictionary = near[1]   # Gebäude -> {Gut: true}: diese Ware geht gerade zum Nachbarn
	var near_in: Dictionary = near[2]    # Gebäude -> {Gut: Menge}, die der Nachbar schon bringt
	reqs.append_array(near[0])
	for b in fort.buildings:
		if not b.built:
			# Baustelle: Material vom Lagerplatz hinbringen (Holz nur, was nicht fürs Feuer gebraucht wird)
			for g in b.build_cost():
				var miss: float = b.site_missing(g)
				if not budget.has(g):
					budget[g] = floorf(fort.amount(g)) - _pending_pickup(g)
				var all := int(minf(ceilf(miss), budget[g]))
				var n := mini(all, fort.crafting.carry_load())
				if n >= 1:
					budget[g] -= all
					reqs.append({"from": fort.stockpile, "to": b, "good": g, "n": n,
							"prio": Config.site_carry_prio, "site": true})
			continue
		for g in b.output:
			if near_out.has(b) and near_out[b].has(g):
				continue
			var dst: Node3D = fort.stockpile
			var room := floorf(room_for(g))
			var n: float = minf(floorf(b.output_free(g)), room)
			if n < 1.0:
				continue
			var prio := 1.0 + n / 10.0
			var urgent: bool = (g == "holz" and fire_low) or (Goods.is_food(g) and food_low) or g == "ruestung" or _coal_wanted(g)
			if g == "ruestung":
				prio += 3.0   # Rüstung für den Held: gleich ins Lager, dort legt er sie an
			if (g == "holz" and fort.labor.rush == "holz") or (Goods.is_food(g) and fort.labor.rush == "nahrung"):
				prio += 2.5   # Eile nach einer Warnung: zuerst ins Lager
			if g == "holz" and fire_low:
				prio += 3.0
			elif Goods.is_food(g) and food_low:
				prio += 2.0
			# normalerweise erst eine volle Ladung abwarten (oder bis das Gebäude stillsteht, voll ist oder Feierabend naht)
			if not (urgent or tidy) and n < fort.crafting.carry_load(b) and (not b.resting and b.output.get(g, 0.0) < b.output_cap()):
				continue
			reqs.append({"from": b, "to": dst, "good": g, "n": int(minf(n, fort.crafting.carry_load(b))), "prio": prio})
		for ig in b.input_goods():
			var need: float = b.input_need(ig) - (near_in[b].get(ig, 0.0) if near_in.has(b) else 0.0)
			if need < 1.0:
				continue
			if ig == "holz":
				# Holz (Werkstatt, Backhaus, Brauerei, Zimmerei, Köhlerei): das Feuer geht vor
				var wood_ok := float(fort.spendable("wood")) - _pending_pickup("holz")
				if wood_ok >= 1.0 and not fire_low:
					var n := int(minf(minf(need, wood_ok), fort.crafting.carry_load(b)))
					reqs.append({"from": fort.stockpile, "to": b, "good": "holz", "n": n,
							"prio": 1.5})
			else:
				# Kochstelle/Backhaus: Getreide (wichtiger, wenn das Essen knapp wird) · Erz, Kohle, Eisen
				var have := floorf(fort.amount(ig)) - _pending_pickup(ig)
				var n2 := int(minf(minf(need, have), fort.crafting.carry_load(b)))
				var pr := 1.6
				if b.kind == "kitchen" or b.kind == "bakery":
					pr = 2.5 if food_low else 1.6
				if n2 >= 1:
					reqs.append({"from": fort.stockpile, "to": b, "good": ig, "n": n2, "prio": pr})
	# Pfeile einsammeln (Wunsch Max): nur, wenn keine Belagerung läuft und niemand zurückgerufen ist
	var sg := fort.get_tree().get_first_node_in_group("siege")
	if not (sg and sg.get("active")) and not Zones.recalled(fort.get_tree()):
		for p in fort.get_tree().get_nodes_in_group("arrow_piles"):
			if p.is_queued_for_deletion():
				continue
			var na := int(minf(floorf(p.output_free("pfeile")), Config.arrow_carry))
			if na >= 1:
				reqs.append({"from": p, "to": fort.stockpile, "good": "pfeile", "n": na, "prio": 1.7})
		for p: Remains in fort.get_tree().get_nodes_in_group("remains"):   # Bonereach: die Toten hereinholen, die nächsten zuerst
			var nd := int(minf(minf(p.output_free("holz"), room_for("holz")), fort.crafting.carry_load()))
			var far := p.global_position.distance_to(Vector3(0, 0, -12))
			if nd >= 1 and far < Config.remains_reach:
				reqs.append({"from": p, "to": fort.stockpile, "good": "holz", "n": nd, "prio": 2.4 - far / 100.0 + (3.0 if fire_low else 0.0)})
		# Ausrüstung von Gefallenen (15. Chat)
		for p in fort.get_tree().get_nodes_in_group("gear_drops"):
			if p.is_queued_for_deletion() or p.good() == "" or p.output_free(p.good()) < 1.0:
				continue
			reqs.append({"from": p, "to": fort.stockpile, "good": p.good(), "n": 1, "prio": 1.8})
	for q in reqs:   # 18.12.: Vorrang aus dem Gebäude-Menü – Material dorthin zuerst
		if q["to"].get("priority") == true:
			q["prio"] += 4.0
	reqs.sort_custom(func(a, b): return a["prio"] > b["prio"])
	return reqs


## Direkt zum Abnehmer (Wunsch Max, 17.12.): Gebäude, die voneinander abhängen, versorgen sich direkt, wenn der
## Abnehmer näher liegt als der Lagerplatz (vorher nur bis 6 m). Z. B. Hof → Backhaus, Holzfäller → Zimmerei,
## Mine → Rennofen. Bei mehreren Abnehmern der nächste. Getragen wird von den Arbeitern selbst (siehe _find_carrier).
## Rückgabe: [Aufträge, {Gebäude: {Gut: true}} für die Lieferanten, {Gebäude: {Gut: Menge}} für die Abnehmer]
func _near_requests(fire_low: bool) -> Array:
	var reqs := []
	var out_used := {}
	var in_given := {}
	var tidy := fort.phase_left() < Config.carry_tidy_seconds
	for b in fort.buildings:
		if not b.built or b.output.is_empty():
			continue
		for g in b.output:
			if g == "ruestung" or (g == "holz" and fire_low):
				continue                 # Rüstung zum Held, Holz zuerst ans Feuer
			var have: float = floorf(b.output_free(g))
			if have < 1.0:
				continue
			var best: Node3D = null
			var best_need := 0.0
			var best_d := INF
			for c in fort.buildings:
				if c == b or not c.built:
					continue
				var need: float = _near_need(c, g) - (in_given[c].get(g, 0.0) if in_given.has(c) else 0.0)
				if need < 1.0:
					continue
				var d := _direct_dist(b.global_position, c)
				if d < best_d:
					best_d = d
					best = c
					best_need = need
			if best == null:
				continue
			var n := int(minf(minf(have, best_need), fort.crafting.carry_load(b)))
			# erst eine volle Ladung (oder so viel, wie gebraucht wird) abwarten, wie beim Lager
			if n < mini(fort.crafting.carry_load(b), int(best_need)) and not (tidy or b.resting or _coal_wanted(g)) \
					and b.output.get(g, 0.0) < b.output_cap():
				continue
			if not out_used.has(b):
				out_used[b] = {}
			out_used[b][g] = true
			if not in_given.has(best):
				in_given[best] = {}
			in_given[best][g] = in_given[best].get(g, 0.0) + n
			reqs.append({"from": b, "to": best, "good": g, "n": n, "prio": 2.0, "near": true})
	return [reqs, out_used, in_given]


## Wartet ein Rennofen auf Holzkohle? Dann geht sie sofort los, statt auf eine volle Ladung zu warten.
func _coal_wanted(g: String) -> bool:
	return g == "holzkohle" and fort.buildings.any(func(b): return b.lacking.has(g))


## So viel will dieses Gebäude von dem Gut haben (0 = braucht es nicht).
func _near_need(c: Node3D, g: String) -> float:
	if g in c.input_goods():
		return c.input_need(g)
	return 0.0


## Weg von p zum Abnehmer c (Luftlinie, Mitte zu Mitte), wenn c näher liegt als das nächste Lager – sonst INF.
func _direct_dist(p: Vector3, c: Node3D) -> float:
	var d := Vector2(p.x - c.global_position.x, p.z - c.global_position.z).length()
	return d if d * d < Fortress._flat_sq(p, fort.store_near(p).global_position) else INF


## Für das Baumenü: welche gebauten Nachbarn würden diese Gebäudeart an dieser Stelle direkt beliefern
## bzw. von ihr beliefert? -> „Holz von Holzfällerhütte · Bretter an Schmiede“ ("" = keine)
func near_partners_text(kind: String, r: Array) -> String:
	var parts := []
	var p := Vector3((r[0] + r[2]) * 0.5, 0.0, (r[1] + r[3]) * 0.5)
	var ins := BuildingData.kind_inputs(kind)
	var outs := BuildingData.kind_outputs(kind)
	for c in fort.buildings:
		if c.kind == "gatework":
			continue
		var cn: String = BuildingData.NAMES.get(c.kind, c.kind)
		var cp: Vector3 = c.global_position
		var d := Fortress._flat_sq(p, cp)
		var from_ok := d < Fortress._flat_sq(cp, fort.store_near(cp).global_position)   # c liefert hierher statt ins Lager
		var to_ok := d < Fortress._flat_sq(p, fort.store_near(p).global_position)       # das neue Gebäude liefert zu c
		for g in BuildingData.kind_outputs(c.kind):
			if from_ok and g in ins:
				var t := "%s from %s" % [Goods.name_of(g), cn]
				if not t in parts:
					parts.append(t)
		for g in outs:
			if to_ok and g in BuildingData.kind_inputs(c.kind):
				var t2 := "%s to %s" % [Goods.name_of(g), cn]
				if not t2 in parts:
					parts.append(t2)
	return " · ".join(parts)


## So viel von einem Gut wollen Träger gerade am Lagerplatz abholen (noch nicht aus dem Lager genommen).
func _pending_pickup(g: String) -> float:
	var n := 0.0
	for r in fort.residents:
		var c: Dictionary = r._carry
		if not c.is_empty() and c["phase"] == 0 and c["from"] == fort.stockpile and c["good"] == g:
			n += c["n"]
	return n


## Wer trägt? 39. Chat (Max): keine freien Träger mehr für die Gebäude – ihre Arbeiter bringen die Ware selbst zum
## Lagerplatz (sobald eine volle Ladung bereitliegt) und holen ihre Zutaten selbst (meist gleich auf dem Rückweg:
## gewählt wird der Arbeiter, der der Abholstelle am nächsten ist). Freie Bewohner tragen nur noch Baumaterial
## (sie sind die Bauleute), Pfeile, Ausrüstung von Gefallenen und in Bonereach die Toten; wird dort das Feuer knapp, holt sie jeder.
func _find_carrier(q: Dictionary) -> Node3D:
	if q.get("near", false):
		# Nachbarn (Wunsch Max): der Arbeiter des Abnehmers holt es sich selbst, sonst bringt es einer des Lieferanten
		for w in q["to"].workers + q["from"].workers:
			if is_instance_valid(w) and w.haul.can_carry():
				return w
		return null
	var b = q["from"]
	var dst = q["to"]
	var src: Vector3 = (fort.store_near(dst.global_position) if b == fort.stockpile else b).global_position
	if b != fort.stockpile and b.get("resting") != null:
		# Ware eines Gebäudes: einer seiner Arbeiter; steht es still (oder ist niemand da), ein anderer (_resting_carrier)
		var w := _nearest_carrier(b.workers, src)
		if w == null and (b.resting or b.workers.is_empty() or b.hut_kind() != ""):
			w = _resting_carrier(b)   # Hütten: Reste im Puffer (die Arbeiter sind draußen und tragen selbst heim)
		return w
	if b == fort.stockpile and dst != fort.stockpile and not q.get("site", false):
		return _nearest_carrier(dst.workers, src) if dst.built else null   # Zutaten: der Arbeiter holt sie selbst
	# Baumaterial, Pfeile, Ausrüstung: freie Bewohner
	var best: Node3D = null
	var best_d := INF
	var all_hands: bool = b is Remains and fort.wood_seconds_left() < 180.0
	for r in fort.residents:
		if not r.haul.can_carry() or not all_hands and (not r.is_free() or r.has_zone_job()):
			continue
		var d: float = r.global_position.distance_squared_to(src)
		if d < best_d:
			best_d = d
			best = r
	return best


## Der Arbeiter aus list, der gerade tragen kann und src am nächsten ist (oder null).
func _nearest_carrier(list: Array, src: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for w in list:
		if is_instance_valid(w) and fort.residents.has(w) and w.haul.can_carry():
			var d: float = w.global_position.distance_squared_to(src)
			if d < best_d:
				best_d = d
				best = w
	return best


## Ein Gebäude hat nichts zu tun, sitzt aber auf seinen Waren – dann bringt sie einer, der zuletzt dort gearbeitet
## hat (15.12., Max: jedes Gebäude bringt seine Waren selbst ins Lager, keine fremden Helfer mehr).
func _resting_carrier(b: Node3D) -> Node3D:
	for w in b.workers + b.last_workers:
		if is_instance_valid(w) and fort.residents.has(w) and w.haul.can_carry():
			return w
	return null


## Wie viel liegt gerade nicht im Lager: an Gebäuden zum Abholen und unterwegs in Händen.
func goods_outside_stock() -> Dictionary:
	var d := {}
	for b in fort.buildings:
		for g in b.output:
			if b.output[g] >= 1.0:
				d[g] = d.get(g, 0.0) + b.output[g]
	for r in fort.residents:
		var c: Dictionary = r.haul.carried()
		if not c.is_empty():
			d[c["good"]] = d.get(c["good"], 0.0) + c["n"]
	return d


## Ein Bewohner stirbt. victim = null -> bevorzugt einer ohne Arbeit, sonst der letzte.
