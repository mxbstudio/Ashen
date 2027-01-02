## Tagesablauf eines Bewohners (aus resident.gd ausgelagert, 20.12.): was er in der Freizeit tut (Nutzen-Wahl
## _choose_act), Essen, Schlafen, Sitzplätze, Dolch schnitzen, sammeln, Nachtarbeit und Ansporn. me = der Bewohner.
class_name ResidentRoutine
extends RefCounted

var _no_dagger := 0.0
var _own := 0                       # für sich selbst getragene Einheiten (Holz fürs Haus / Nahrung für den Vorrat)
var _own_target: Variant = null      # Baum-Index (int) bzw. Pilzstelle (Node3D)
var _no_forage := 0.0
var _was_child := false
var _eat_tavern := 0               # Stufe des Wirtshauses, in dem er gerade isst (0 = am Lager)
var _eat_mood := 0.0               # 56. Chat: Schankwirt – so viel Stimmung zusätzlich beim Essen

var me: Resident


func _init(host: Resident) -> void:
	me = host


# --- Nachtarbeit (18.12., Max) ---------------------------------------------------------------------------------------
## Hat sein Gebäude „Night work“ an und hat er zum Feierabend noch Config.overtime_min_energy, arbeitet er weiter
## (_ph() bleibt "work"), bis die Energie unter Config.energy_break_at fällt – dann geht er schlafen (keine Pause).
## Preis: Stress, Fleißige halb.
var _overtime := false
var _ot_ready := false             # Feierabend noch nicht geprüft (wird jeden Arbeitstag wieder scharf)


func _overtime_step(f: Node3D) -> void:
	var real: String = "night" if f.defense.bell_on else f.phase(me.shift())
	var ok: bool = me.job != null and is_instance_valid(me.job) and me.job.built and me.job.night_work and me.job.workers.has(me) \
			and not me.night_shift() and not f.defense.bell_on and me.satiety >= Config.hungry_below
	if real == "work":
		_overtime = false
		_ot_ready = true
	elif _ot_ready:
		_ot_ready = false
		_overtime = ok and me.energy >= Config.overtime_min_energy
	elif _overtime and (not ok or me.energy < Config.energy_break_at + 3.0):   # vor der Pause: lieber schlafen
		_overtime = false
	if _overtime:   # alle 0,5 s
		me.mind.fear(0.5 * Config.overtime_mood / (Config.day_length * (1.0 - Config.work_share)) * (0.5 if me.has_trait("fleissig") else 1.0))


# --- Ansporn (18.12.): kommt der Held an einem Arbeitenden vorbei, zeigt er kurz „+20 %“ -----------------------------
var _spurred := false
var _spur_cd := 0.0


func _spur_step() -> void:
	_spur_cd -= 0.5
	var now := me.is_working() and me.spurred()
	if now and not _spurred and _spur_cd <= 0.0:
		_spur_cd = 20.0
		me._number("+%d %%" % roundi(Config.hero_spur * 100), Color(1, 0.85, 0.4))
	_spurred = now


## Kinder sind kleiner; werden sie erwachsen, wachsen sie.
func _update_size() -> void:
	var c := me.is_child()
	me.scale = Vector3.ONE * (0.65 if c else 1.0)
	if _was_child and not c:
		var f := me._fort()
		if f:
			f.message.emit("%s has grown up." % me.res_name)
			f.labor._assign_jobs()
	_was_child = c


## Zweimal pro Sekunde: Soll er gerade Freizeit haben, arbeiten oder heim?
func _life_decide() -> void:
	var f := me._fort()
	if f == null:
		return
	if me.is_child() != _was_child:
		_update_size()
	_overtime_step(f)
	_spur_step()
	var recalled: bool = Zones.recalled(me.get_tree())
	var phase: String = me._ph()
	if me.state == Resident.State.LIFE:
		if recalled and me.is_exposed():
			_end_life()
			me._go_home()
		elif phase == "work" and not me.is_child() and not me._act in ["eat", "plea", "forge"] and not recalled and not me.duty._duty_busy() \
				and not (me._act.begins_with("duty") and me.duty._jobless()):
			_end_life()
		elif phase == "night" and not me._act in ["sleep", "eat", "duty_wood", "plea", "forge", "comfort"] and not me.duty._duty_busy():
			_start_act(_choose_act())
		return
	if me.state == Resident.State.HOME:
		if me.is_child() or phase != "work" or me.satiety < Config.starving_below:
			_start_life()
		elif me.duty._jobless() and me._wait <= 0.0:
			# 19.12.: wer keine feste Arbeit hat, hilft auch tagsüber, wenn Feuer oder Essen knapp werden
			var d: Array = f.labor.duty_for(me)
			if not d.is_empty():
				me.state = Resident.State.LIFE
				_start_act(d[0])
				me.thought = d[2]
	elif me.state == Resident.State.FOLLOW and (phase == "night" or me.satiety < Config.hungry_below or not me.haul.porter):
		me._go_home()   # Träger: Nachtruhe, Hunger oder abbestellt – mit der Ladung zum Lager
	elif me.state == Resident.State.CARRY and me.satiety < Config.hungry_below:
		# Hunger geht vor: die Ladung kommt ins Lager, dann essen (vorher konnte ein Träger verhungern)
		me.haul.drop_carry()
		me.haul._after_carry()
		_start_life()
	elif me.state in [Resident.State.OUT, Resident.State.WORK] and not me._fleeing:
		# Feierabend (oder großer Hunger): mit der Ladung heim
		if phase != "work" or me.satiety < Config.hungry_below:
			me._go_home()


func _start_life() -> void:
	me.state = Resident.State.LIFE
	_start_act(_choose_act())


func _end_life() -> void:
	me._stand_up()
	if _own > 0 and me._act == "forage" and me.house:
		me.pantry = minf(me.pantry + _own, Config.pantry_max)
	elif me._act.begins_with("duty"):
		me.duty._duty_drop()   # abgebrochen: was er trägt, kommt ins Lager
	_own = 0
	me._act = ""
	me.activity = ""
	me.state = Resident.State.HOME
	me._wait = 0.5
	me._pick_home_target()


## Was tut er jetzt in seiner freien Zeit? 19.12. Nutzen-Rechnung (Utility-AI): jede mögliche Tätigkeit bekommt Punkte
## nach Dringlichkeit und Charakter, dazu ein Zufall, der mit der Klugheit kleiner wird (Klugheit 5: immer das Beste).
## Was er dabei denkt, steht im Bewohner-Menü (thought).
func _choose_act() -> String:
	var f := me._fort()
	var o := []   # [Punkte, Tätigkeit, Gedanke]
	var night := me._ph() == "night"
	if me.satiety < Config.hungry_below:
		o.append([0.95, "eat", "Hunger gnaws at me."])
	elif me.house and me.pantry >= 1.0 and me.satiety < Config.snack_below and not me.is_child():
		o.append([0.85, "snack", "A bite from my own stores."])
	if night and me.satiety >= 30.0:
		o.append([0.8, "sleep", "Night has come. Sleep, while the fire holds."])
	var chore: Array = f.labor.duty_for(me)   # Feuer und Essen knapp – erst das Dorf, dann das Vergnügen
	if not chore.is_empty():
		o.append([0.5 + 0.45 * chore[1] + (0.08 if me.has_trait("fleissig") else 0.0), chore[0], chore[2]])
	var needy: Resident = f.life.to_comfort(me)
	if needy != null:   # 30.12.: Angehörige zuerst, für Einsame die Prediger und Ruhigen
		o.append([0.9 if f.life.close_to(me, needy) else 0.6, "comfort", "%s is not well. I'll go over." % needy.res_name])
	if night:
		return _best(o, "sleep", "Night has come. Sleep, while the fire holds.")
	if f.life.feast_active():
		o.append([0.75, "feast", "The whole village is at the feast. Tonight we forget the dark."])   # Stufe 8
	if me.is_child():
		return _best(o + [[0.5, "play", "Playing by the fire."]], "play", "")
	if Zones.recalled(me.get_tree()):
		return _best(o + [[0.9, "social", "The bell called us in. Better stay close to the fire."]], "social", "")
	if me._wants_arrow_trip():
		o.append([0.7, "arrows", "These arrows belong in the stores."])
	if me.energy < Config.drive_tired and me.satiety >= 30.0:
		o.append([0.65 + (Config.drive_tired - me.energy) / 100.0, "sleep", "My bones ache. A short rest."])
	if me.mood < Config.drive_mood_low + (15.0 if me.has_trait("aengstlich") else 0.0) or me.grief > 0.0 or me.mind.stress > 40.0:
		var c := _cheer_act(f)   # Stimmung heben: Gesellschaft, Kirche, Wirtshaus
		o.append([0.6, c, ("I still see %s's face." % me.mourns) if me.grief > 0.0 and me.mourns != "" else "My heart is heavy."])
	if me.mad_stage() > 0 and me.prayed_day != f.day and f.life.altar_level() > 0:
		o.append([0.55 + 0.1 * me.mad_stage(), "altar", "The mushrooms whisper. Only the altar is quiet."])
	if me.bond_kind != "Partner":
		o.append([0.2 if me.has_trait("fleissig") else 0.35, "social", "Some company by the fire."])
	# eigener Garten am Haus (Wunsch Max): irgendwann anlegen, dann ab und zu Gemüse für den eigenen Vorrat ernten
	if me.house != null and not me.house.garden and f.construction.garden_allowed(me.house):
		o.append([0.4, "garden_build", "A patch of earth by the house could feed us."])
	if me.house != null and me.house.garden and me.house.veg >= 1.0 and me.pantry < Config.pantry_max - 0.5:
		o.append([0.45, "garden", "The vegetables are ready."])
	if me.house != null and me.pantry < Config.pantry_max - 1 and _no_forage <= 0.0 \
			and f.labor.zone_with("food") != "":
		o.append([0.4, "forage", "Our own shelf is nearly bare."])
	if not me.has_dagger and _no_dagger <= 0.0 and me._rng.randf() < Config.dagger_chance:
		o.append([0.45, "dagger", "I want a blade of my own before the next siege."])   # Freizeit-Projekt
	# sonst üben (nur lernen, nichts herstellen – Max: Variante A): Kampf auf dem Übungsplatz oder an der Arbeitsstelle
	var p := Config.drive_practice + (0.25 if me.has_trait("fleissig") else 0.0) - (0.2 if me.has_trait("aengstlich") else 0.0)
	var cat := practice_cat()
	if me.combat < float(Config.combat_max):
		o.append([0.3 * p, "train", "The dead will come again. My arm must be ready."])
	if cat != "":
		o.append([0.35 * p, "practice", "Practice makes the work lighter."])
	return _best(o, "social", "Some company by the fire.")


## Höchste Punkte gewinnen; je einfältiger, desto mehr Zufall (Config.wits_noise je Stufe unter 5).
func _best(o: Array, fallback: String, why: String) -> String:
	var best := fallback
	var top := -1.0
	me.thought = why
	var noise := Config.wits_noise * (5 - me.wits)
	for x in o:
		var v: float = x[0] + me._rng.randf() * noise
		if v > top:
			top = v
			best = x[1]
			me.thought = x[2]
	if me.wits <= 1 and not best.begins_with("duty") and me._fort().wood_seconds_left() < me._fort().phase_left() + 60.0:
		me.thought = "The fire looks low. Someone will see to it."   # Einfältige merken es, tun aber nichts
	return best


## Was kann er an seiner Arbeitsstelle üben? "" = nichts (keine Arbeitsstelle im Dorf oder schon ausgelernt).
func practice_cat() -> String:
	if me.job == null or not is_instance_valid(me.job) or not me.job.built:
		return ""
	var cat: String = me.job.skill_cat()
	if cat == "" or cat == "kampf" or me.skill_level(cat) >= Config.skill_max:
		return ""
	return cat


## Schlechte Stimmung oder Trauer: was ihm bisher am besten geholfen hat (Altar, Wirtshaus, Gesellschaft am Feuer).
func _cheer_act(f: Node3D) -> String:
	var opts := ["social"]
	if f.life.altar_level() >= 1:   # 23.12. (Max): Bewohner beten ab Stufe 1
		opts.append("altar")
	if f.life.eat_place()["tavern"] > 0:
		opts.append("tavern")
	if me.grief > 0.0 and me.mourns != "" and f.life._cemetery() != null and f.life.grave_of(me.mourns) != Vector3.INF:
		return "grave"   # Friedhof: Trauernde besuchen das Grab
	return me.mind.best_relief(opts)


## Schlafqualität jetzt (Werte von Max): Ort + satt/hungrig, Kleidung, Paar im eigenen Haus, Belagerung.
func sleep_quality() -> float:
	var f := me._fort()
	var q := Config.sleep_q_fire
	if me.house:
		q = Config.sleep_q_home
	if me.satiety >= 60.0:
		q += Config.sleep_fed_bonus
	elif me.satiety < 40.0:
		q -= Config.sleep_hungry_malus
	if f:
		for g in f.clothed:
			if f.clothed[g]:
				q += Config.sleep_clothes_bonus / 2.0
		var sg := me.get_tree().get_first_node_in_group("siege")
		if sg and sg.last_night == f.day and f.phase() != "work":
			q -= Config.sleep_siege_malus
	if me.house and me.bond_kind == "Partner" and me.house.residents.any(func(x): return is_instance_valid(x) and x.res_name == me.bond_name):
		q += Config.sleep_couple_bonus
	return clampf(q - me.mind.stress * Config.stress_sleep, 0.1, 1.15)   # 30.12.: wer angespannt ist, schläft schlecht


## Für das Menü „Bewohner“: „hat gut geschlafen (Haus)“.
func sleep_text() -> String:
	if me.sleep_q < 0.0:
		return ""
	var w := "well" if me.sleep_q >= 0.85 else ("poorly" if me.sleep_q >= 0.65 else "badly")
	return "slept %s (%s, %d %%)" % [w, me.sleep_place, roundi(minf(me.sleep_q, 1.0) * 100)]


func _start_act(a: String) -> void:
	if me._act.begins_with("duty") and a != me._act:
		me.duty._duty_drop()
	me._stand_up()
	me._act = a
	me._act_t = 0.0
	_own_target = null
	var f := me._fort()
	var fire: Vector3 = f.FIRE_POS
	match a:
		"eat":
			var place: Dictionary = f.life.eat_place(me)
			_eat_tavern = place["tavern"]
			_eat_mood = place.get("mood", 0.0)
			_take_seat(place)
			me.activity = "eats at the Tavern" if _eat_tavern > 0 else "gets something from storage"
			me._path_to(place["pos"])
		"snack":
			me.activity = "eats at home from own stock"
			me._path_to(me.house.bed_pos())
		"sleep":
			me.sleep_place = "house" if me.house else "by the fire"
			me.activity = ("sleeping" if me._ph() == "night" else ("takes a nap" if me.energy >= 25.0 else "goes to bed early")) \
					+ ("" if me.house else " by the fire")
			me._path_to(me.house.bed_pos() if me.house else me._around(fire, 2.5, 3.5))
		"forage", "duty_food":
			me.activity = "gathers food for home" if a == "forage" else "Food is running short – gathering for the stores"
			var z2: String = f.labor.zone_with("food") if a == "forage" else f.labor.duty_zone("food", me)
			var best: Node3D = null
			for r in me.get_tree().get_nodes_in_group("resources"):
				if r.zone_id == z2 and r.is_available() and not me._taken_by_other(r):
					best = r
					break
			if best:
				best.set_meta("claim", me)
			if best == null:
				_no_forage = 30.0
				_start_act("sleep" if a == "duty_food" and me._ph() == "night" else _choose_act())
				return
			_own_target = best
			me._path_to(best.global_position)
		"duty_wood":
			var zw: String = f.labor.duty_zone("wood", me)
			var forest := me.get_tree().get_first_node_in_group("forest")
			var tw: int = Zones.nearest_tree(me.get_tree(), zw, 0.0, me) if forest and zw != "" else -1
			if tw < 0:
				if _own > 0:
					me.duty._duty_to_stock()
				else:
					_start_act("sleep" if me._ph() == "night" else "social")
				return
			me.activity = "The fire won't last the night – fetching wood"
			_own_target = tw
			me._path_to(forest.work_at(tw, me)[0])
		"duty_cook":
			me.activity = "Food is running short – cooking porridge"
			me.duty._duty_phase = 0
			me.duty._duty_made = 0
			me._path_to(f.store_near(me.global_position).drop_spot(me._rng))
		"dagger":
			_own = 0
			if me.dagger_wood < 1:
				var zw: String = f.labor.zone_with("wood")
				var forest2 := me.get_tree().get_first_node_in_group("forest")
				var t2: int = Zones.nearest_tree(me.get_tree(), zw, 0.0, me) if forest2 and zw != "" else -1
				if t2 < 0:
					_no_dagger = 60.0
					_start_act(_choose_act())
					return
				me.activity = "gets wood for a dagger"
				_own_target = t2
				me._path_to(forest2.tree_pos(t2))
			elif me.dagger_stone < 1:
				var zs: String = f.labor.zone_with("stone")
				var rock: Node3D = null
				var rd := INF
				for r in me.get_tree().get_nodes_in_group("rocks"):
					# in einer beleuchteten Steinzone – oder (ohne Steinzone) ein Felsen nah vor dem Tor
					if r.is_available() and not me._taken_by_other(r) and (Zones.node_in_zone(me.get_tree(), zs, r) if zs != "" \
							else r.global_position.distance_to(Resident.GATE_OUT) < Config.dagger_rock_range):
						var dd := me.global_position.distance_to(r.global_position)
						if dd < rd:
							rd = dd
							rock = r
				if rock == null:
					_no_dagger = 60.0
					_start_act(_choose_act())
					return
				me.activity = "breaks stone for a dagger"
				rock.set_meta("claim", me)
				_own_target = rock
				me._path_to(rock.global_position + (me.global_position - rock.global_position).normalized() * (rock.reach() * 0.8))
			else:
				me.activity = "carves a stone dagger"
				me._path_to(me.house.bed_pos() if me.house else me._around(fire, 2.5, 3.5))
		"garden_build":
			me.activity = "plants a garden by the house"
			me._path_to(me.house.bed_pos())
		"garden":
			me.activity = "harvests vegetables from own garden"
			me._path_to(me.house.bed_pos())
		"practice":
			me.activity = "practices voluntarily: %s (level %d)" % [Resident.SKILLS[practice_cat()], me.skill_level(practice_cat())]
			me._path_to(me.job.work_spot() + Vector3(me._rng.randf_range(-0.8, 0.8), 0, me._rng.randf_range(-0.8, 0.8)))
		"arrows":
			me.activity = "brings %d arrows to storage" % me.pocket_arrows
			me._path_to(f.store_near(me.global_position).drop_spot(me._rng))
		"grave":
			me.activity = "visits the grave of %s" % me.mourns
			var gp: Vector3 = f.life.grave_of(me.mourns)
			me._path_to(gp if gp != Vector3.INF else f.kind_spot("cemetery"))
		"altar":
			me.activity = "prays at the Altar" if me.grief <= 0.0 else "seeks comfort at the Altar"
			me._path_to(f.kind_spot("altar") + Vector3(me._rng.randf_range(-0.5, 0.5), 0, me._rng.randf_range(-0.3, 0.3)))
		"tavern":
			me.activity = "sits in the Tavern"
			var place: Dictionary = f.life.eat_place(me)
			_take_seat(place)
			me._path_to(place["pos"])
		"train":
			me.activity = "trains for combat (level %d)" % int(me.combat)
			me._path_to(f.life.training_spot() + Vector3(me._rng.randf_range(-1.2, 1.2), 0, me._rng.randf_range(0.8, 1.4)))
		"social":
			me.activity = "sits by the fire"
			me._path_to(me._around(fire, 2.2, 3.2))
		"comfort":
			_own_target = f.life.to_comfort(me)
			if _own_target == null:
				_start_act("social")
				return
			_own_target.mind.helper = me
			_told = false
			_walk_t = 0.0
			me.activity = "goes to comfort %s" % _own_target.res_name
			me._path_to(_own_target.global_position)
		"play":
			me.activity = "playing"
			me._path_to(me._around(fire, 2.0, 4.5))
		"feast":
			me.activity = "celebrates the village feast"
			me._path_to(me._around(f.life.festground_pos(), 1.0, 3.2))


func _life_step(delta: float) -> void:
	_no_forage -= delta
	_no_dagger -= delta
	if not me.is_exposed() and me.hp < me.max_hp():
		var rate := Config.resident_heal_per_second * (0.5 if me.has_trait("kraenklich") else 1.0)
		me.hp = minf(me.hp + rate * delta, me.max_hp())
		me._update_hp_bar()
	var f := me._fort()
	match me._act:
		"eat":
			if not me._follow_path(delta, me._speed()):
				return
			_face_seat(delta)
			me._act_t += delta
			if me._act_t < (8.0 if _seat_b else (4.0 if _eat_tavern > 0 else 2.0)):
				return
			_eat(f)
			_after_act()
		"snack":
			if not me._follow_path(delta, me._speed()):
				return
			me._act_t += delta
			if me._act_t < 2.0:
				return
			var n := minf(me.pantry, (95.0 - me.satiety) / Config.meal_satiety)
			if n > 0.0:
				me.pantry -= n
				me.satiety = minf(me.satiety + n * Config.meal_satiety, 100.0)
				var veg := minf(n, me.pantry_veg)   # erst das Gemüse aus dem Garten, dann die selbst gesammelten Pilze
				me.pantry_veg -= veg
				me.digest(n - veg, veg)
			_after_act()
		"sleep":
			if not me._lying:
				if not me._follow_path(delta, me._speed()):
					return
				me._lie_down()
			# Schlafqualität (elfter Chat): bestimmt, wie schnell die Energie zurückkommt (1 = in einer Nacht ganz voll)
			me.sleep_q = sleep_quality()
			if me._ph() == "night" and not me.activity.begins_with("sleeping"):
				me.activity = "sleeping" + ("" if me.house else " by the fire")
			var k := minf(me.sleep_q, 1.0)
			me.energy = minf(me.energy + delta * 100.0 / (Config.day_length * (1.0 - Config.work_share - Config.free_share)) * k, 100.0)
			var ph: String = me._ph()
			if ph == "work" or (ph == "free" and me.energy >= 95.0):
				_after_act()   # Morgen – oder nach dem Nickerchen ausgeschlafen
		"forage", "duty_food":
			if me.duty._duty_phase == 2:
				me.duty._duty_deliver(delta)
			else:
				_forage_step(delta, f)
		"duty_wood":
			me.duty._duty_wood_step(delta)
		"forge":
			me.duty._forge_step(delta, f)
		"plea":
			me.duty._plea_step(delta, f)
		"duty_cook":
			me.duty._duty_cook_step(delta, f)
		"garden_build":
			if me.house == null or me.house.garden:
				_after_act()
				return
			if not me._follow_path(delta, me._speed()):
				return
			me._act_t += delta * me.skill_factor("feld")
			me.train("feld", delta)
			me.rotation.z = sin(me._act_t * 9.0) * 0.08
			if me._act_t >= Config.home_garden_build_time:
				me.rotation.z = 0.0
				if f.construction.garden_allowed(me.house):
					me.house.make_garden()
					f.message.emit("%s has planted a garden by the house." % me.res_name)
					me.accomplish(Config.pride_free)
				_after_act()
		"garden":
			if me.house == null or not me.house.garden:
				_after_act()
				return
			if not me._follow_path(delta, me._speed()):
				return
			me._act_t += delta * me.skill_factor("feld")
			me.train("feld", delta)
			if me._act_t >= 3.0:
				var got: float = me.house.harvest(floorf(Config.pantry_max - me.pantry))
				if got > 0.0:
					me.pantry += got
					me.pantry_veg += got
					me._number("+%d vegetables for home" % int(got), Color(0.6, 1, 0.5))
				_after_act()
		"practice":
			var cat := practice_cat()
			if cat == "":
				_after_act()
				return
			if not me._follow_path(delta, me._speed()):
				return
			me._act_t += delta
			me.rotation.z = sin(me._act_t * 9.0) * 0.08   # übt die Handgriffe – stellt aber nichts her
			me.train(cat, delta)
			if me._act_t > Config.drive_practice_time:
				me.rotation.z = 0.0
				_after_act()
		"arrows":
			if me._follow_path(delta, me._speed()):
				me._drop_pocket_arrows()
				_after_act()
		"grave":
			if not me._follow_path(delta, me._speed() * 0.8):
				return
			me._act_t += delta
			if me._act_t > 12.0:
				me.grief = maxf(me.grief - Config.grave_visit_grief, 0.0)
				me.mind.soothe("grave", Config.grave_visit_mood)
				if me.grief <= 0.0:
					me.mourns = ""
				_after_act()
		"tavern", "altar":
			if not me._follow_path(delta, me._speed()):
				return
			_face_seat(delta)
			me._act_t += delta
			if me._act_t > (12.0 if me._act == "tavern" else 15.0):
				if me._act != "tavern":
					me.mind.soothe("altar", Config.drive_church_mood)
					me.grief = maxf(me.grief - 30.0, 0.0)
					if me.prayed_day != f.day and f.life.altar_level() > 0:
						me.prayed_day = f.day
						me.madness = maxf(me.madness - Config.altar_resident[mini(f.life.altar_level(), 3) - 1], 0.0)
				else:
					me.mind.soothe("tavern", Config.drive_social_mood)
					if f.amount("bier") >= 1.0:   # ein Krug Bier (wie zum Essen)
						f.add_good("bier", -1.0)
						me.mind.joy(Config.beer_mood, "bier")
				_after_act()
		"train":
			if not me._follow_path(delta, me._speed()):
				return
			me._act_t += delta
			me.rotation.z = sin(me._act_t * 12.0) * 0.12   # Schwertübungen
			var before := int(me.combat)
			me.combat = minf(me.combat + delta / Config.train_seconds_per_level, float(Config.combat_max))
			if int(me.combat) > before:
				me._number("Combat level %d" % int(me.combat), Color(1, 0.8, 0.5))
				f.message.emit("%s has trained: combat level %d" % [me.res_name, int(me.combat)])
			if me._act_t > 25.0:
				me.rotation.z = 0.0
				_after_act()
		"feast":
			if not me._follow_path(delta, me._speed()):
				return
			me._act_t += delta
			me.rotation.y += delta * 2.5            # tanzt um den Maibaum
			me.position.y = absf(sin(me._act_t * 6.0)) * 0.12
			f.life.courtship_tick(me, delta)
			if me._act_t > 15.0 or not f.life.feast_active():
				me.position.y = 0.0
				me.mind.remember("feast")
				_after_act()
		"comfort":
			_comfort_step(delta, f)
		"social", "play":
			if not me._follow_path(delta, me._speed() * (1.2 if me._act == "play" else 1.0)):
				return
			me._act_t += delta
			if me._act == "social":
				f.life.courtship_tick(me, delta)
				_gaze(delta, f)
			if me._act_t > (20.0 if me._act == "social" else 8.0):
				if me._act == "social":
					me.mind.soothe("social", Config.drive_social_mood)   # Gesellschaft tut gut
				_after_act()
		_:
			_after_act()


## Beistand (30.12.): geht zu dem, dem es schlecht geht (auch mit ans Grab oder an den Altar), bleibt bei ihm und tröstet.
var _told := false                 # hat dabei schon etwas gesagt


func _comfort_step(delta: float, f: Fortress) -> void:
	var o := _own_target as Resident if is_instance_valid(_own_target) else null
	if o == null or not f.life.can_be_comforted(o, me) or f.under_siege() or _walk_t > Config.comfort_walk:
		_comfort_end(o)
		return
	var to := o.global_position - me.global_position
	to.y = 0.0
	if to.length() > 1.7:
		_walk_t += delta
		_repath -= delta
		if _repath <= 0.0 or me._path.is_empty():
			_repath = 0.8
			me._path_to(o.global_position - to.normalized() * 1.2)
		me._follow_path(delta, me._speed() * 1.1)
		return
	me._path.clear()
	me.face(o.global_position, delta)
	if o._path.is_empty() and not o._lying:
		o.face(me.global_position, delta)
	me.activity = "comforts %s" % o.res_name
	me._act_t += delta
	if not _told and me._act_t > 1.0 and not o._lying:
		_told = f.musings.say(me, "comforting", {"who": o.res_name})
	if me._act_t >= Config.comfort_time:
		if not me.mind.comfort(o):
			f.musings.say(me, "failing", {"who": o.res_name})
		_comfort_end(o)


func _comfort_end(o: Resident) -> void:
	if o != null and o.mind.helper == me:
		o.mind.helper = null
	_after_act()


var _walk_t := 0.0
var _repath := 0.0


## Am Feuer sieht man ihm an, was ihn bewegt: Angespannte schauen in der Dämmerung zum Wald, wer dem Hüter nichts mehr
## glaubt, dreht ihm den Rücken zu.
func _gaze(delta: float, f: Fortress) -> void:
	var h := me.get_tree().get_first_node_in_group("player") as Node3D
	if h != null and me.loyalty < Config.shun_keeper and h.global_position.distance_to(me.global_position) < 5.0:
		me.face(me.global_position * 2.0 - h.global_position, delta)
	elif me.mind.stress > 40.0 and f.phase() != "work":
		me.face(me.global_position + Vector3(0, 0, -5), delta)


func _after_act() -> void:
	var f := me._fort()
	if me._ph() == "work" and not me.is_child() and me.satiety >= Config.starving_below:
		_end_life()
	else:
		_start_act(_choose_act())


## 52. Chat (Max): Im Wirtshaus setzt er sich an einen freien Platz am Tisch (sonst isst er im Stehen).
var _seat_b: Node3D = null
var _seat_face := 0.0


func _take_seat(place: Dictionary) -> void:
	_seat_b = place.get("seat")
	_seat_face = place.get("face", 0.0)


func _face_seat(delta: float) -> void:
	if _seat_b:
		me.rotation.y = lerp_angle(me.rotation.y, _seat_face, minf(delta * 8.0, 1.0))


## Essen: im Wirtshaus (sättigt besser, hebt die Stimmung) oder am Lager (nicht so befriedigend).
## Neunter Chat (Wunsch Max): Jede Sorte sättigt anders und gibt Energie; er wählt, was er zuletzt nicht hatte.
func _eat(f: Node3D) -> void:
	var per_food := Config.meal_satiety * (1.0 + Config.tavern_satiety_per_level * _eat_tavern)
	if me.satiety >= 95.0:
		return
	var got := 0.0
	var pilze := 0.0
	var ate := []
	for _i in 6:
		if me.satiety >= 95.0:
			break
		var id: String = f.life.pick_meal(me.meals, me.mad_stage() > 0)   # wer schon Stimmen hört, meidet Pilze
		if id == "":
			break
		var sat: float = per_food * Goods.satiety_of(id)
		var units := minf(minf((95.0 - me.satiety) / sat, 1.0), f.amount(id))
		if units <= 0.0:
			break
		f.add_good(id, -units)
		got += units
		if id == "pilze":
			pilze += units
		me.satiety = minf(me.satiety + units * sat, 100.0)
		me.meals.append(id)
		# 28. Chat (Wunsch Max): alle Speisen gleich – Abwechslung gibt einen kleinen Energie-Bonus
		me.energy = minf(me.energy + (Goods.energy_of(id) + me.diet_bonus() * Config.diet_energy) * units, 100.0)
		ate.append(Goods.name_of(id))
	while me.meals.size() > Config.diet_meals:
		me.meals.pop_front()
	me.digest(pilze, got - pilze)
	if not ate.is_empty():
		me.activity = "eats " + ", ".join(ate)
	if got > 0.0 and not me.is_child() and f.amount("bier") < 1.0:
		me.mind.miss("bier", Config.beer_mood * 0.5)
	elif got > 0.0 and not me.is_child():
		# Etappe 8: ein Krug Bier zum Essen hebt die Stimmung (zählt auch als Nahrung)
		f.add_good("bier", -1.0)
		me.satiety = minf(me.satiety + per_food * 0.5, 100.0)
		me.mind.joy(Config.beer_mood, "bier")
	if got > 0.0:
		f.hearth.fire("schlund", me.global_position)
	if got <= 0.0:
		me._number("nothing to eat …", Color(1, 0.5, 0.4))
		me.mind.remember("hunger")
	elif _eat_tavern > 0:
		me.mind.joy(Config.tavern_mood * _eat_tavern + _eat_mood, "tavern")
	else:
		me.mind.hurt(3.0)   # am Lager schnell etwas hinunterschlingen – nicht befriedigend


## Freizeit-Projekt Dolch (Wunsch Max, zehnter Chat): Holz und Stein besorgt er sich selbst (nicht aus dem Lager),
## dann schnitzt er ihn zu Hause bzw. am Feuer. Mit Dolch hilft er anderen Bewohnern kräftiger.
func _dagger_step(delta: float, f: Node3D) -> void:
	if me.has_dagger:
		_after_act()
		return
	if not me._follow_path(delta, me._speed()):
		return
	if me.dagger_wood < 1:
		var forest := me.get_tree().get_first_node_in_group("forest")
		if forest == null or typeof(_own_target) != TYPE_INT or not forest.has_wood(_own_target):
			_after_act()
			return
		if me.chop(_own_target, 1.0, 1, delta) > 0:
			me.dagger_wood = 1
			me._number("Wood for the dagger", Color(1, 0.75, 0.45))
			_start_act("dagger")
		return
	me._act_t += delta
	me.rotation.z = sin(me._act_t * 9.0) * 0.08
	if me.dagger_stone < 1:
		var rock = _own_target
		if rock == null or typeof(rock) != TYPE_OBJECT or not is_instance_valid(rock) or not rock.is_available():
			_after_act()
			return
		if me._act_t >= Config.worker_gather_seconds / (me.efficiency() * me.skill_factor("sammeln")):
			if rock.take_one():
				me.dagger_stone = 1
				me._number("Stone for the dagger", Color(0.75, 0.75, 0.8))
			_start_act("dagger")
	elif me._act_t >= Config.dagger_carve_time / me.skill_factor("handwerk"):
		me.rotation.z = 0.0
		me.train("handwerk", Config.dagger_carve_time)
		me.has_dagger = true
		me.dagger_wood = 0
		me.dagger_stone = 0
		me._number("Stone dagger!", Color(1, 0.9, 0.5))
		me.accomplish(Config.pride_free)
		f.message.emit("%s has carved a stone dagger." % me.res_name)
		_after_act()


func _forage_step(delta: float, f: Node3D) -> void:
	var node = _own_target
	if node == null or not is_instance_valid(node):
		_after_act()
		return
	var for_stock := me._act == "duty_food"
	if _own >= (Config.duty_load if for_stock else 2) or not node.is_available():
		if _own == 0:
			_after_act()
			return
		if for_stock:
			me.duty._duty_to_stock()
			return
		if me._path.is_empty() and me.global_position.distance_to(me.house.bed_pos()) > 1.0:
			me._path_to(me.house.bed_pos())
		if me._follow_path(delta, me._speed()):
			me.pantry = minf(me.pantry + _own, Config.pantry_max)
			me._number("+%d food for home" % _own, Color(0.5, 1, 0.85))
			_own = 0
			_after_act()
		return
	if me._path.size() == 1 and me._flat(me.global_position, node.global_position) < 0.95:
		me._path.clear()   # vor den Pilzen knien, nicht mitten darin
	if not me._follow_path(delta, me._speed()):
		return
	me._act_t += delta
	me.face(node.global_position, delta)
	if me.body.picked(me._act_t, Config.worker_gather_seconds / (me.efficiency() * me.skill_factor("sammeln")) * f.crafting.tool_factor("food")):
		me._act_t = 0.0
		me.train("sammeln", Config.worker_gather_seconds)
		if node.take_one():
			_own += 1
