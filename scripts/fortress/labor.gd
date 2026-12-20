## Arbeit im Dorf (aus fortress.gd ausgelagert, 20.12.): Bewohner auf Gebäude verteilen, freie Helfer, Bedarf,
## Fundzonen draußen, Freizeit-Pflicht (Holz, Brei, Essen) und Eile. fort = die Festung.
class_name Labor
extends RefCounted

const ResidentScript := preload("res://scripts/fortress/resident.gd")

var fort: Fortress   # die Festung


func _init(host: Fortress) -> void:
	fort = host


# --- Eile (19.12., ersetzt Fokus-Netz und Mindestwerte – das übernehmen Dorfrat und Pflichten) -----------------
var rush := ""                     # "holz" / "nahrung": nach einer Warnung (Bitte) bis zum nächsten Morgen zuerst das holen


## Bewohner verteilen. Grundsatz: Max teilt über das Menü ein – niemand wird automatisch
## aus einem Gebäude abgezogen. Es passiert nur zweierlei:
##  1. Wer über die gewünschte Zahl hinaus eingeteilt ist (Max hat "−" gedrückt), wird frei.
##  2. Freie Bewohner füllen offene Gebäudeplätze (gewünschte Zahl > besetzt).
## In Zonen draußen gehen nur noch selbstständige Helfer (Einteilen dorthin gestrichen, 51. Chat).
func _assign_jobs() -> void:
	# 1. Gebäude: Tote und Überzählige raus; ruhende Gebäude lassen ihre Arbeiter frei
	for b in fort.buildings:
		if b.resting and not b.workers.is_empty():
			b.last_workers = b.workers.duplicate()   # sie bringen die liegen gebliebene Ware weg (16. Chat)
		var list: Array[Node3D] = []
		for w in b.workers:
			if fort.residents.has(w) and not b.resting and (not w.has_zone_job() or w.zone_id.begins_with("b:")) \
					and list.size() < b.wanted_workers():
				list.append(w)
		b.set_workers(list)
	# 2. freie Bewohner auf offene Plätze (wer gerade in der Festung ist, zuerst)
	var free: Array[Node3D] = []
	for r in fort.residents:
		if r.is_free() and not _in_building(r):
			free.append(r)
	free.sort_custom(func(a, b): return (a.state == 0 and not a.auto_job) and not (b.state == 0 and not b.auto_job))
	# 18.12.: Gebäude mit Vorrang zuerst – fehlt dort dann noch jemand, kommt er aus einem Gebäude ohne Vorrang
	for b in fort.buildings:
		if not b.priority or b.resting:
			continue
		var list: Array[Node3D] = b.workers.duplicate()
		while list.size() < b.wanted_workers():
			var w: Node3D = free.pop_front() if not free.is_empty() else _spare_worker()
			if w == null:
				break
			w.set_zone_job("", "")
			list.append(w)
		b.set_workers(list)
	for kind in ["kitchen", "bakery", "farm", "cattle", "henhouse", "pigsty", "woodcutter",
			"gatherer", "smithy", "mine", "charcoal", "sawmill",
			"sheepfold", "quarry",
			"herbgarden", "workshop", "infirmary",
			"cemetery", "fisherhut", "ashcatcher"]:
		for b in fort.buildings:
			if b.kind != kind:
				continue
			if b.resting:
				continue
			var list: Array[Node3D] = b.workers.duplicate()
			while list.size() < b.wanted_workers() and not free.is_empty():
				var w: Node3D = free.pop_front()
				w.set_zone_job("", "")   # selbstständiger Helfer kommt zurück
				list.append(w)
			b.set_workers(list)
	for r in fort.residents:
		var j: Node3D = null
		for b in fort.buildings:
			if b.workers.has(r):
				j = b
		r.assign(j)
	fort.defense._hand_out_bows()


## Vorrang: ein Arbeiter aus einem Gebäude ohne Vorrang (das unwichtigste zuerst, Küche und Backhaus zuletzt).
func _spare_worker() -> Node3D:
	var order := ["ashcatcher", "fisherhut", "cemetery", "infirmary", "workshop", "herbgarden",
			"quarry", "sheepfold", "sawmill", "charcoal", "mine", "smithy", "gatherer",
			"woodcutter", "pigsty", "henhouse", "cattle", "farm", "bakery", "kitchen"]
	for kind in order:
		for b in fort.buildings:
			if b.kind == kind and not b.priority and not b.workers.is_empty():
				var list: Array[Node3D] = b.workers.duplicate()
				var w: Node3D = list.pop_back()
				b.set_workers(list)
				return w
	return null


func _in_building(r: Node3D) -> bool:
	for b in fort.buildings:
		if b.workers.has(r):
			return true
	return false


## Bewohner ohne jede Arbeit.
func free_count() -> int:
	var n := 0
	for r in fort.residents:
		if r.is_free():
			n += 1
	return n


## Freie Bewohner, die gerade selbstständig helfen – {Art: Anzahl}.
func helpers() -> Dictionary:
	var out := {}
	for r in fort.residents:
		if r.auto_job:
			out[r.zone_kind] = out.get(r.zone_kind, 0) + 1
	return out


## Wie dringend braucht das Lager gerade Holz, Nahrung, Stein? (0 = gar nicht, >1 = dringend)
func needs() -> Dictionary:
	var w := 2.0 if fort.wood_seconds_left() < 180.0 else 1.0 - fort.wood / fort.wood_cap()
	var days := fort.food_days()
	var f := 2.0 if days < 2.0 else clampf(1.0 - days / 20.0, 0.0, 1.0)   # Etappe 5: nach Tagen, nicht nach Lagergrenze
	var st := 0.6 * (1.0 - fort.stone / fort.stone_cap())
	# Eile nach einer Warnung: mehr freie Helfer holen das (bis das Lager voll ist), die anderen treten zurück
	if rush == "holz" and fort.wood < fort.wood_cap() - 1:
		w = maxf(w, 3.0)
		f *= 0.2 if days >= 2.0 else 1.0
		st *= 0.2
	elif rush == "nahrung" and fort.food < fort.food_cap() - 1:
		f = maxf(f, 3.0)
		w *= 0.2 if fort.wood_seconds_left() >= 180.0 else 1.0
		st *= 0.2
	return {"wood": w, "food": f, "stone": st}


## Gibt es in dieser Zone gerade etwas von dieser Art zu holen (und ist sie hell)?
## who = der fragende Bewohner: Stellen, die ein anderer schon reserviert hat, zählen nicht (zehnter Chat –
## sonst liefen alle „hilft bei: Nahrung“ zu einer belegten Stelle und wieder zurück).
func zone_has(id: String, kind: String, who: Node3D = null) -> bool:
	if id == "" or not Zones.is_lit(fort.get_tree(), id):
		return false
	match kind:
		"wood":
			return Zones.nearest_tree(fort.get_tree(), id) >= 0
		"food":
			for r in fort.get_tree().get_nodes_in_group("resources"):
				if r.is_available() and not claimed_by_other(r, who) and Zones.node_in_zone(fort.get_tree(), id, r):
					return true
		"stone":
			for r in fort.get_tree().get_nodes_in_group("rocks"):
				if r.is_available() and not claimed_by_other(r, who) and Zones.node_in_zone(fort.get_tree(), id, r):
					return true
	return false


## Hat ein anderer Bewohner (nicht who) diese Fundstelle reserviert und ist auf dem Weg/dabei?
static func claimed_by_other(node: Node3D, who: Node3D) -> bool:
	var c = node.get_meta("claim") if node.has_meta("claim") else null
	if c == null or not is_instance_valid(c) or c == who or not c.is_alive():
		return false
	return c._node == node or (typeof(c.routine._own_target) == TYPE_OBJECT and c.routine._own_target == node)


## Eine helle Zone, in der es gerade etwas von dieser Art zu holen gibt ("" = keine).
func _zone_with(kind: String) -> String:
	for z in ZoneDefs.all_zones():
		if zone_has(z["id"], kind):
			return z["id"]
	return ""


## Ausweich-Arbeit für einen Bewohner, dessen Zone leer ist: das Dringendste, was das Lager braucht –
## zuerst in seiner eigenen Zone, sonst in der nächsten hellen Zone. [] = nichts Sinnvolles zu tun.
func fallback_for(r: Node3D) -> Array:
	var need := needs()
	var kinds := ["wood", "food", "stone"]
	kinds.sort_custom(func(a, b): return need[a] > need[b])
	var zones: Array = []
	for z in ZoneDefs.all_zones():
		zones.append(z["id"])
	zones.sort_custom(func(a, b): return Zones.center(fort.get_tree(), a).distance_to(r.global_position) \
			< Zones.center(fort.get_tree(), b).distance_to(r.global_position))
	for k in kinds:
		if need[k] <= Config.smart_min_need:
			continue
		for z in zones:
			if zone_has(z, k, r):
				return [z, k]
	return []


## Freie Bewohner verteilen sich selbst auf das, was das Lager am dringendsten braucht.
## Wer schon unterwegs ist, wird nicht unterbrochen, solange seine Arbeit noch gebraucht wird.
func _auto_jobs() -> void:
	if Zones.recalled(fort.get_tree()):
		return
	var need := needs()
	var zone_for := {}
	for k in need:
		zone_for[k] = _zone_with(k)
	var free := fort.residents.filter(func(r): return r.is_free() and r.state != 4 and r.hp >= r.max_hp() * 0.6)
	# Baustellen brauchen Leute im Lager (Träger und Bauleute): so viele bleiben daheim bzw. kommen zurück
	var keep_home := fort.construction.site_hands_needed()
	if keep_home > 0:
		free.sort_custom(func(a, b): return not a.auto_job and b.auto_job)   # wer daheim ist, zuerst
		while keep_home > 0 and not free.is_empty():
			var r: Node3D = free.pop_front()
			if r.auto_job:
				r.set_zone_job("", "")
			keep_home -= 1
	# wer schon hilft, zuerst (damit er bleiben kann)
	free.sort_custom(func(a, b): return a.auto_job and not b.auto_job)
	for r in free:
		var keep: bool = r.auto_job and need.get(r.zone_kind, 0.0) > Config.smart_min_need \
				and zone_has(r.zone_id, r.zone_kind)   # nur bleiben, wenn es in SEINER Zone noch etwas gibt
		if keep:
			need[r.zone_kind] -= Config.smart_need_per_helper
			continue
		var best := ""
		var best_v := Config.smart_min_need
		for k in need:
			if need[k] > best_v and zone_for[k] != "":
				best_v = need[k]
				best = k
		if best == "":
			if r.auto_job:
				r.set_zone_job("", "")   # nichts zu tun: zurück ans Feuer
			continue
		r.set_zone_job(zone_for[best], best, true)
		need[best] -= Config.smart_need_per_helper


## Gebäude-Arbeiter ändern (aus dem Einteilen-Menü). "+" geht nur mit einem freien Bewohner.
func change_building_workers(b: Node3D, delta: int) -> bool:
	var n: int = (b.wanted_workers() if b.resting else b.workers.size()) + delta   # vom tatsächlich besetzten Stand aus
	if n < 0 or n > b.capacity() or (delta > 0 and free_count() <= 0):
		return false
	b.wanted = n
	_assign_jobs()
	return true


# --- Freizeit-Pflicht (19.12., Max: „Feuer und Nahrung im Blick haben und sich drum kümmern, wenn es knapp wird“) ---

## 19.12.: Was das Dorf den Hüter gerade fragt ({} = nichts) – für ui/request_card.gd (läuft ohne Pause weiter).
## Vorschläge des Rats trägt der Vorsteher vor, wenn der Held im Dorf ist (pleas.gd).
func current_request() -> Dictionary:
	return fort.pleas.request()


## Sieht r, dass Feuer oder Essen knapp werden, und hilft er? [Tätigkeit, Dringlichkeit 0–1, Gedanke] oder [].
## Wie früh er es merkt, hängt an der Klugheit: 1 nie, 2 erst wenn es brennt, 3 wenn es heute knapp wird, 4–5 Tage
## voraus (Bilanz aus dem Dorfgedächtnis). Müde (Energie < Config.duty_min_energy) und Kinder nie; höchstens
## Config.duty_helpers der Bewohner je Pflicht. Nachts nur Holz, und nur im Hain.
func duty_for(r: Node3D) -> Array:
	if r.is_child() or r.energy < Config.duty_min_energy or r.haul.porter or r.wits <= 1:
		return []
	var cap := maxi(2, int(fort.residents.size() * Config.duty_helpers))
	var w: int = r.wits
	# Holz: brennt das Feuer bis zum Morgen (+ Rand)? Kluge rechnen einen halben bzw. ganzen Tag weiter.
	var need := Config.day_length - fort.day_time + Config.duty_fire_margin
	var thr: float = need * [0.0, 0.6, 1.0, 1.0, 1.0][w - 1] + Config.day_length * [0.0, 0.0, 0.0, 0.5, 1.0][w - 1]
	var left := fort.wood_seconds_left()
	if left < thr and _on_duty("duty_wood") < cap and duty_zone("wood", r) != "":
		return ["duty_wood", clampf(1.3 - left / thr, 0.0, 1.0),
				"The fire won't last the night. I'll fetch wood." if left < need
				else "The woodpile shrinks faster than it grows. Better now than in the dark."]
	if r._ph() == "night" or _on_duty("duty_cook") + _on_duty("duty_food") >= cap:
		return []
	# Essen: reicht es noch Config.duty_food_days (Kluge: länger, wenn mehr hinaus- als hereinkommt)?
	var days := fort.food_days()
	var dthr: float = Config.duty_food_days * [0.0, 0.5, 1.0, 1.0, 1.0][w - 1]
	if w >= 4 and fort.ledger.ready() and fort.ledger.net("food") < 0.0:
		dthr += w - 2.0
	if days >= dthr:
		return []
	var u := clampf(1.3 - days / dthr, 0.0, 1.0)
	var soon := "" if days < Config.duty_food_days else "The stores won't last much longer. "
	if fort.amount("getreide") >= 1.0:
		return ["duty_cook", u, soon + "There's grain in the stores and nothing in the pot. I'll cook."]
	if duty_zone("food", r) != "":
		return ["duty_food", u, soon + "The stores are thin. I'll gather what the land still gives."]
	return []


## Wo holt r in der Freizeit Holz bzw. Essen? Nachts nur im Hain hinter dem Lager.
func duty_zone(kind: String, r: Node3D) -> String:
	if r._ph() == "night":
		return "hain" if zone_has("hain", kind, r) else ""
	return nearest_zone_with(kind, r.global_position)


func _on_duty(act: String) -> int:
	return fort.residents.filter(func(x): return x._act == act and x.state == ResidentScript.State.LIFE).size()


## Nächste helle Zone, in der es gerade etwas von dieser Art gibt ("" = keine).
func nearest_zone_with(kind: String, from: Vector3) -> String:
	var best := ""
	var best_d := INF
	for z in ZoneDefs.all_zones():
		if zone_has(z["id"], kind):
			var d := Zones.center(fort.get_tree(), z["id"]).distance_to(from)
			if d < best_d:
				best_d = d
				best = z["id"]
	return best
