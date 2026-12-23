## Leben im Dorf (aus fortress.gd ausgelagert, 20.12.): Stimmung, Gräber und Trauer, Dorffest, Mahlzeiten,
## Altar, Häuser beziehen, Paare und Kinder, Übungsplatz, wo gegessen wird. fort = die Festung.
class_name VillageLife
extends RefCounted

const HutScript := preload("res://scripts/fortress/hut.gd")

var graves: Array = []             # [Name, Todesursache] – Gräber an der Westmauer
var burials: Array = []            # 21. Chat: Namen der Toten, die der Totengräber noch bestatten muss
var restless := {}                 # 16.12.: noch nicht bestattete Tote: Name → Todestag (stehen nachts als Wiedergänger auf)

var fort: Fortress   # die Festung


func _init(host: Fortress) -> void:
	fort = host


# --- Dorffest (Stufe 8): Max setzt es im Lager-Menü an, gefeiert wird in der nächsten Freizeit am Festplatz.
var feast_planned := false         # angesetzt, wartet auf die Freizeit
var feast_t := 0.0                 # so lange (s) hebt das letzte Fest noch die Stimmung
var feast_cool := 0.0              # so lange (s) bis zum nächsten möglichen Fest
var feasts_held := 0               # so viele Feste wurden schon gefeiert
var _desert_acc := 0.0
var _grave_nodes: Array[Node3D] = []


# --- Stimmung (v0.3) -------------------------------------------------------------

## Zielwert der Stimmung: satt, Feuer sicher, Prediger, Wahn des Hüters …
func mood_target() -> float:
	var t := 55.0
	if fort.food <= 0.0:
		t -= 35.0
	elif fort.food >= fort.residents.size() * 2:
		t += 10.0
	if fort.wood_seconds_left() < 180.0:
		t -= 15.0
	else:
		t += 5.0
	t += 8.0 * fort.trait_count("prediger")
	# Etappe 9: Kirche, gute Kleidung, abwechslungsreiches Essen
	t += church_mood()   # Abwechslung beim Essen zählt jetzt je Bewohner (personal_mood)
	if feast_t > 0.0:
		t += Config.feast_mood   # Stufe 8: Dorffest
	for g in fort.clothed:
		if fort.clothed[g]:
			t += Config.clothes_mood / 2.0
	var player := fort.get_tree().get_first_node_in_group("player")
	if player:
		t -= [0.0, 0.0, 12.0, 25.0][player.madness.stage()]   # die Bewohner fürchten den Wahn des Hüters
	return clampf(t, 5.0, 95.0)


func _mood_step(dt: float) -> void:
	var target := mood_target()
	for r in fort.residents:
		var own := target - (30.0 if r.grief > 0.0 else 0.0) + personal_mood(r)
		r.mood = move_toward(r.mood, own, Config.mood_rate * dt)
		r.grief = maxf(r.grief - dt * grief_rate(), 0.0)   # Kirche und Friedhof: Trost
		r.pride = maxf(r.pride - Config.pride_decay * dt, 0.0)   # 24. Chat: Stolz klingt ab
		r.pride_cd -= dt
	# Verzweifelte verlassen vielleicht die Festung (einmal pro Minute würfeln)
	_desert_acc += dt
	while _desert_acc >= 60.0:
		_desert_acc -= 60.0
		for r in fort.residents.duplicate():
			if r.mood < Config.desert_mood and r.state == 0 and fort._rng.randf() < Config.desert_chance * (1.5 - r.loyalty / 100.0):
				fort.remove_resident(r, "%s has left the fortress – the despair was too great." % r.res_name)
				fort.mood_shock(-5.0)
				break


# --- Gräber -----------------------------------------------------------------------

## Grabsteine an der Westmauer (innen), mit Namen.
func _update_graves() -> void:
	var cem := _cemetery()
	var cap := 18 if cem == null else maxi(18, Config.cemetery_graves * cem.level)
	while _grave_nodes.size() < graves.size() and _grave_nodes.size() < cap:
		var i := _grave_nodes.size()
		var g := Node3D.new()
		fort.add_child(g)
		g.position = Vector3(-13.6 + (i % 3) * 0.8, 0, -9.8 + (i / 3) * 0.9)   # 34. Chat: Randwabe links vom Tor
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.7, 0.18)
		m.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.38, 0.4)
		m.material_override = mat
		m.position.y = 0.35
		m.rotation.y = PI / 2.0
		g.add_child(m)
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.fixed_size = true
		l.pixel_size = 0.0007
		l.font_size = 24
		l.outline_size = 6
		l.modulate = Color(0.8, 0.8, 0.85, 0.75)
		l.position.y = 1.0
		g.add_child(l)
		_grave_nodes.append(g)
	for i in _grave_nodes.size():
		_grave_nodes[i].position = _grave_pos(i, cem)
	for i in _grave_nodes.size():
		var idx := graves.size() - _grave_nodes.size() + i   # die jüngsten Gräber zeigen
		(_grave_nodes[i].get_child(1) as Label3D).text = "† " + str(graves[idx][0])


## Friedhof (elfter Chat): der erste fertige – oder null.
func _cemetery() -> Node3D:
	for b in fort.buildings:
		if b.kind == "cemetery" and b.built:
			return b
	return null


## Platz des i-ten Grabsteins: auf dem Friedhof (4 nebeneinander) – ohne Friedhof an der Westmauer.
func _grave_pos(i: int, cem: Node3D) -> Vector3:
	if cem != null and i < Config.cemetery_graves * cem.level:
		var rows: int = 3 * cem.level
		var p: Vector3 = cem.global_position - fort.global_position
		return p + Vector3(-1.2 + (i % 4) * 0.8, 0, -0.9 + (i / 4) * (2.6 / maxf(rows, 1)))
	return Vector3(-12.0 + (i % 3) * 0.9, 0, -7.6 + (i / 3) * 1.2)   # 34. Chat: Kern-Wabe links hinter dem Tor


## Wo liegt dieser Tote? Für den Grabbesuch – Vector3.INF, wenn es kein Grab (mehr zu sehen) gibt.
func grave_of(dead: String) -> Vector3:
	for i in _grave_nodes.size():
		var idx := graves.size() - _grave_nodes.size() + i
		if idx >= 0 and graves[idx][0] == dead:
			return _grave_nodes[i].global_position + Vector3(0, 0, 0.6)
	return Vector3.INF


## Trauer vergeht schneller: Kirche (doppelt), Friedhof (+50 %), Totengräber pflegt die Gräber (+50 %, 21. Chat).
func grief_rate() -> float:
	var cem := _cemetery()
	var dig: float = Config.gravedigger_grief if cem != null and not cem.workers.is_empty() else 0.0
	return 1.0 + (1.0 if altar_level() >= 2 else 0.0) + (Config.cemetery_grief if cem != null else 0.0) + dig


## Trauerfeier (21. Chat): der Totengräber hat einen Verstorbenen bestattet – alle Trauernden fassen sich etwas.
func bury_next(_cem: Node3D) -> void:
	if burials.is_empty():
		return
	var dead: String = burials.pop_front()
	restless.erase(dead)
	_comfort("%s was buried – the funeral comforts everyone a little." % dead)


## Trauernde fassen sich etwas, alle schöpfen Mut (Trauerfeier, erlöster Wiedergänger).
func _comfort(text: String) -> void:
	for r in fort.residents:
		if r.grief > 0.0:
			r.grief = maxf(r.grief - Config.burial_grief, 0.0)
		r.mood = minf(r.mood + Config.burial_mood, 100.0)
	fort.message.emit(text)


## 16.12. (Max): Wer seit dem Vortag tot und noch nicht bestattet ist, steht heute Nacht draußen als Wiedergänger auf.
func _restless_rise() -> void:
	var sp := fort.get_tree().get_first_node_in_group("spawner")
	for dead in restless.keys():
		if restless[dead] < fort.day and sp:
			restless.erase(dead)
			burials.erase(dead)
			sp.spawn_restless(dead)
			fort.message.emit("%s found no rest and walks outside." % dead)


## Ein Wiedergänger wurde erschlagen: er findet Ruhe, das Dorf fasst sich wie bei einer Trauerfeier.
func restless_rest(dead: String) -> void:
	_comfort("%s has found rest." % dead)


func update_graves() -> void:
	_update_graves()


# --- Dorffest (Stufe 8) -----------------------------------------------------------

## Warum kann gerade kein Fest angesetzt werden? "" = es geht.
func feast_blocker() -> String:
	if not fort._has_built("festground"):
		return "Upgrade the campfire to a Feast Ground first."
	if feast_planned:
		return "The feast is set – it will be celebrated in the next free time."
	if feast_cool > 0.0:
		return "The last feast was only recently (again in %.1f days)." % (feast_cool / Config.day_length)
	if fort.food_total() - fort.amount("bier") < Config.feast_food:
		return "Not enough food: %d food needed (not counting ale)." % Config.feast_food
	if fort.amount("bier") < Config.feast_beer:
		return "Not enough ale: %d needed." % Config.feast_beer
	return ""


func plan_feast() -> bool:
	if feast_blocker() != "":
		return false
	feast_planned = true
	fort.message.emit("Village feast set – in the next free time there'll be a celebration at the Feast Ground!")
	return true


func feast_active() -> bool:
	return feast_t > 0.0 and fort.phase() == "free" and fort._has_built("festground")


func festground_pos() -> Vector3:
	for b in fort.buildings:
		if b.kind == "festground" and b.built:
			return b.position
	return Vector3.ZERO


func _feast_step(dt: float) -> void:
	feast_cool = maxf(feast_cool - dt, 0.0)
	feast_t = maxf(feast_t - dt, 0.0)
	if not feast_planned or fort.phase() != "free":
		return
	feast_planned = false
	var siege := fort.get_tree().get_first_node_in_group("siege")
	if (siege and siege.get("active")) or fort.food_total() - fort.amount("bier") < Config.feast_food \
			or fort.amount("bier") < Config.feast_beer or not fort._has_built("festground"):
		fort.message.emit("The village feast is off – there's not enough food or ale (or there's a siege).")
		return
	fort.add_good("bier", -float(Config.feast_beer))
	# aufgetischt wird von allem etwas (Vielfalt!), nicht nur das, was zuerst verdirbt
	var need := float(Config.feast_food)
	var sorts := []
	for id in Goods.EAT_ORDER:
		if id != "bier" and fort.amount(id) >= 1.0:
			sorts.append(id)
	while need > 0.01 and not sorts.is_empty():
		var each := need / sorts.size()
		for id in sorts.duplicate():
			var take := minf(each, fort.amount(id))
			fort.add_good(id, -take)
			need -= take
			if fort.amount(id) < 0.01:
				sorts.erase(id)
	feasts_held += 1
	feast_t = Config.feast_days * Config.day_length
	feast_cool = Config.feast_cooldown_days * Config.day_length
	fort.mood_shock(Config.feast_mood * 0.5)   # sofort spürbar, der Rest kommt über mood_target()
	Sfx.play_at("gate", festground_pos(), 0.0, 0.0)
	fort.message.emit("Village feast! Everyone celebrates at the Feast Ground – mood +%d for %s days." % [int(Config.feast_mood),
			str(Config.feast_days)])


## Was isst ein Bewohner als Nächstes? (Wunsch Max, neunter Chat) Eine Sorte, die er zuletzt nicht gegessen hat –
## bei Gleichstand zuerst, was verdirbt, sonst in der alten Ess-Reihenfolge. Bier nicht (das gibt es zum Essen dazu).
func pick_meal(recent: Array, no_shrooms := false) -> String:
	var best := ""
	var best_score := INF
	for i in Goods.EAT_ORDER.size():
		var id: String = Goods.EAT_ORDER[i]
		if id == "bier" or fort.amount(id) < 0.05:
			continue
		var score: float = recent.count(id) * 100.0 + (1000.0 if no_shrooms and id == "pilze" else 0.0) + (0.0 if Goods.SPOILS.has(id) else 50.0) + i
		if score < best_score:
			best_score = score
			best = id
	return best


## Durchschnittliche Abwechslung der Erwachsenen (verschiedene Sorten in den letzten Mahlzeiten).
func diet_average() -> float:
	var n := 0
	var sum := 0
	for r in fort.residents:
		if not r.is_child():
			n += 1
			sum += r.diet_sorts()
	return float(sum) / n if n > 0 else 0.0


## Höchste Stufe eines fertigen Altars (0 = keiner). 19.12.: Altar und Kloster sind eins.
func altar_level() -> int:
	var l := 0
	for b in fort.buildings:
		if b.kind == "altar" and b.built:
			l = maxi(l, b.level)
	return l


## Stimmung durch den Altar: ab Stufe 2 für alle (+2 je weitere Stufe), dazu die Reliquien darin.
func church_mood() -> float:
	var l := altar_level()
	if l == 0:
		return 0.0
	return (Config.church_mood + 2.0 * (l - 2) if l >= 2 else 0.0) + Config.relic_mood * fort.relics.kept


## Einem Bewohner steigen die Pilze zu Kopf (nächste Wahnstufe): Meldung, sobald es jeden Vierten trifft, und bei Verlorenen.
func went_mad(r: Node3D) -> void:
	if r.mad_stage() == 3:
		fort.message.emit("%s is lost to the mushrooms." % r.res_name)
		return
	var n: int = fort.residents.filter(func(o): return o.mad_stage() > 0).size()
	if r.mad_stage() == 1 and n * 4 >= fort.residents.size() and (n - 1) * 4 < fort.residents.size():
		fort.message.emit("The mushrooms whisper to %s and others. The village needs grain%s." % [r.res_name, "" if altar_level() > 0 else " or an altar"])


## Persönliche Stimmung: Haus, Partner, Kinder heben sie – Hunger und Müdigkeit drücken sie.
func personal_mood(r: Node3D) -> float:
	var m := 0.0
	m -= Config.shroom_mood[r.mad_stage()]   # 23.12.: Pilz-Wahn
	m += r.pride   # 24. Chat: Stolz (besser geworden, etwas geschafft)
	if r.satiety < 25.0:
		m -= 15.0
	if r.energy < 25.0:
		m -= 8.0
	if r.sleep_q >= 0.0:
		m += (minf(r.sleep_q, 1.0) - 0.8) * Config.sleep_mood   # Schlafqualität (elfter Chat): gut +4, am Feuer −6
	if r.is_child():
		return m + 5.0
	if r.house:
		m += 6.0 + (Config.timber_mood if r.house.fine else 0.0)   # Fachwerk: warm, trocken, sicher
	elif fort.day > 1:
		m -= 4.0
	if r.bond_kind == "Partner":
		m += 5.0
	if children_of(r) > 0:
		m += 4.0
	return m


func children_of(r: Node3D) -> int:
	if r.house == null:
		return 0
	var n := 0
	for c in r.house.residents:
		if is_instance_valid(c) and c.is_child():
			n += 1
	return n


## Bauplatz für diesen Bewohner (sein reservierter, sonst ein freier – der wird reserviert).
## Wohnwabe (34. Chat): fehlende Häuser im Kreis um den Brunnen anlegen, ab Stufe Config.house_fine_level Fachwerk.
func add_homes(b: Node3D) -> void:
	var mine := fort.huts.filter(func(h): return h.get_meta("wabe", null) == b)
	for i in range(mine.size(), b.house_count()):
		var h := Node3D.new()
		h.set_script(HutScript)
		var p: Vector3 = b.home_spot(i)
		h.face = (b.global_position - p).normalized()
		h.fine = b.level >= Config.house_fine_level
		h.set_meta("wabe", b)
		fort.add_child(h)
		h.global_position = p
		fort.huts.append(h)
		mine.append(h)
	for h in mine:
		h.set_fine(b.level >= Config.house_fine_level)
	fort.construction._update_solid()
	_fill_homes()


## Wer noch kein Haus hat, zieht in ein Haus mit freiem Platz – Paare zusammen (wenn beide Platz finden), dann die
## übrigen. Leben in einem Haus nur noch Kinder, kümmern sich die Neuen um sie.
func _fill_homes() -> void:
	for x in fort.residents:
		if x.house != null or x.is_child() or not x.is_alive():
			continue
		var p: Node3D = fort.find_resident(x.bond_name) if x.bond_kind == "Partner" else null
		var need := 2 if p != null and p.house == null and not p.is_child() else 1
		var best: Node3D = null
		for h in fort.huts:
			if Config.hut_places - h.adults() < need:
				continue
			if p != null and p.house == h:
				best = h
				break
			if best == null or h.adults() > best.adults():
				best = h                 # lieber zu anderen dazu als allein in ein leeres Haus
		if best == null and p != null and p.house != null and Config.hut_places - p.house.adults() >= 1:
			best = p.house               # zum Partner
		if best == null:
			continue
		var kids: int = best.residents.size() - best.adults()
		_move_into(x, best)
		var with := ""
		if need == 2:
			_move_into(p, best)
			with = " and " + p.res_name
		fort.message.emit("%s%s move into a house%s." % [x.res_name, with, " and look after the children" if kids > 0 and best.adults() <= need else ""] if need == 2
				else "%s moves into a house%s." % [x.res_name, " and looks after the children" if kids > 0 and best.adults() <= 1 else ""])
		Sfx.play_at("gate", best.global_position, -4.0, 0.0)


func _move_into(r: Node3D, h: Node3D) -> void:
	r.house = h
	h.move_in(r)


func training_spot() -> Vector3:
	return Fortress.TRAINING_POS


## Gemeinsame Zeit am Feuer: zwei Erwachsene ohne Partner (und keine Geschwister) kommen sich näher.
var _court := {}                   # "A|B" -> Sekunden


func courtship_tick(r: Node3D, dt: float) -> void:
	if r.is_child() or r.bond_kind == "Partner" or r.mood < 40.0:
		return
	for o in fort.residents:
		if o == r or o.state != 9 or o._act != "social" or o.is_child() or o.bond_kind == "Partner":
			continue
		if o.bond_name == r.res_name or o.mood < 40.0:
			continue
		if o.global_position.distance_to(r.global_position) > 4.0:
			continue
		var names := [r.res_name, o.res_name]
		names.sort()
		var key := "|".join(names)
		_court[key] = _court.get(key, 0.0) + dt * 0.5   # beide melden sich – also je die halbe Zeit
		if _court[key] >= Config.courtship_needed:
			_court.erase(key)
			fort.bond(r, o, "Partner")
			fort.message.emit("%s and %s are now a couple." % [r.res_name, o.res_name])
			r.mood = minf(r.mood + 15.0, 100.0)
			o.mood = minf(o.mood + 15.0, 100.0)
			# zusammenziehen: wer ein Haus hat, nimmt den anderen auf
			var h: Node3D = r.house if r.house else o.house
			if h:
				for x in [r, o]:
					if x.house and x.house != h:
						x.house.move_out(x)
					x.house = h
					h.move_in(x)
		return


## Nachts: Paare mit eigenem Haus bekommen manchmal ein Kind (wenn Platz ist und das Essen reicht).
func _night_births() -> void:
	var done := {}
	for r in fort.residents.duplicate():
		if r.bond_kind != "Partner" or r.house == null or r.is_child() or done.has(r):
			continue
		var p := fort.find_resident(r.bond_name)
		if p == null or p.house != r.house:
			continue
		done[p] = true
		done[r] = true
		# 19.12. (Dorf-Simulation: Boom 31 → 95): ein Kind braucht einen freien Wohnplatz und mehr Essen herein als hinaus
		if not fort.has_room() or not fort.ledger.ready() or fort.ledger.net("food") <= 0.0:
			continue
		if (r.mood + p.mood) / 2.0 < 55.0 or fort._rng.randf() > Config.child_chance:
			continue
		var traits := []
		for t in [r.traits, p.traits]:
			if not t.is_empty():
				traits.append(t[fort._rng.randi() % t.size()])
		var id := fort.new_identity()
		id["traits"] = traits.slice(0, 1) if (fort._rng.randf() < 0.6 and not traits.is_empty()) else ResidentData.roll_traits(fort._rng)
		id["age"] = 0.0
		id["satiety"] = 90.0
		id["wits"] = clampi(roundi((r.wits + p.wits) / 2.0) + fort._rng.randi_range(-1, 1), 1, 5)   # 19.12.: Klugheit wird vererbt
		var c := fort._add_resident(r.house.bed_pos(), id)
		c.house = r.house
		r.house.move_in(c)
		Sfx.play_at("levelup", r.house.global_position, -6.0, 0.0)
		fort.message.emit("%s and %s have had a child: %s" % [r.res_name, p.res_name, c.res_name])
		fort.mood_shock(4.0)


## Übungsplatz: zwei Holzpfähle mit Querbalken.
func _make_training_post() -> void:
	var post := Node3D.new()
	fort.add_child(post)
	post.position = Fortress.TRAINING_POS
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.33, 0.2)
	for x in [-0.6, 0.6]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 1.6, 0.18)
		m.mesh = bm
		m.material_override = mat
		m.position = Vector3(x, 0.8, 0)
		post.add_child(m)
	var bar := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.5, 0.15, 0.15)
	bar.mesh = bb
	bar.material_override = mat
	bar.position = Vector3(0, 1.3, 0)
	post.add_child(bar)
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.font_size = 24
	l.outline_size = 6
	l.modulate = Color(1, 0.85, 0.65, 0.7)
	l.text = "Training Ground"
	l.position.y = 2.1
	post.add_child(l)


# --- Essen: Wirtshaus oder Lager (v0.4) ---------------------------------------------------

func tavern_level() -> int:
	for b in fort.buildings:
		if b.is_inn():
			return b.inn_level()
	return 0


## Wo isst man? Im Wirtshaus, sonst am Lager (Vorratslager, ohne das am Feuer). {"pos", "tavern": Stufe}
## r: wer essen geht – im Wirtshaus bekommt er einen Platz am Tisch („seat“, „face“), solange einer frei ist.
func eat_place(r: Node3D = null) -> Dictionary:
	for b in fort.buildings:
		if b.is_inn() and r:
			var i: int = b.staff.take_seat(r)
			if i >= 0:
				return {"pos": b.staff.seats[i][0], "tavern": b.inn_level(), "seat": b, "face": b.staff.seats[i][1],
						"mood": b.staff.helper("mood")}
		if b.is_inn():
			return {"pos": b.work_spot() + Vector3(fort._rng.randf_range(-0.8, 0.8), 0, fort._rng.randf_range(-0.8, 0.8)),
					"tavern": b.inn_level(), "mood": b.staff.helper("mood")}
	for b in fort.buildings:
		if b.kind == "storehouse" and b.built:
			return {"pos": b.work_spot() + Vector3(fort._rng.randf_range(-0.6, 0.6), 0, fort._rng.randf_range(-0.6, 0.6)), "tavern": 0}
	var a := fort._rng.randf() * TAU
	return {"pos": Fortress.FIRE_POS + Vector3(cos(a), 0, sin(a)) * 2.6, "tavern": 0}
