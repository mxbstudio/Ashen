## Freizeit-Pflicht und Bitten eines Bewohners (aus resident.gd ausgelagert, 20.12.): Holz fürs Feuer, Brei kochen,
## Essen fürs Lager sammeln, den Hüter um etwas bitten, Gedanken fürs Bewohner-Menü. me = der Bewohner.
class_name ResidentDuty
extends RefCounted

var _duty_phase := 0                # Freizeit-Pflicht (19.12.): 0 = holen/sammeln, 1 = kochen, 2 = zum Lagerplatz
var _duty_made := 0                 # … so viel Brei schon gekocht

var me: Resident


func _init(host: Resident) -> void:
	me = host


# --- Freizeit-Pflicht (19.12.): Holz fürs Feuer, Brei kochen, Essen für das Lager sammeln (fortress.labor.duty_for) ----

## 19.12.: Was er gerade denkt (Bewohner-Menü). In der Freizeit der Grund seiner Wahl, sonst nach seiner Lage.
func thought_text() -> String:
	if me.is_child():
		return "Playing by the fire." if me.thought == "" or me.state != Resident.State.LIFE else me.thought
	if me.satiety < Config.hungry_below:
		return "Hunger gnaws at me."
	match me.state:
		Resident.State.LIFE:
			return me.thought
		Resident.State.CARRY:
			return "The others are waiting for this load."
		Resident.State.BUILD:
			return "Every wall we raise is a night we survive."
		Resident.State.DEFEND, Resident.State.WATCH, Resident.State.HELP:
			return "Hold. Don't look into the dark."
		Resident.State.FOLLOW:
			return "Following the Keeper. Someone has to carry it all."
		Resident.State.HEAL:
			return "Not everyone can be saved. I can try."
	if me.on_break:
		return "A breath, then back to it."
	if me.routine._overtime:
		return "One more hour. The village needs it."
	if me.job != null or me.has_zone_job():
		return "Work keeps the dark at bay."
	return "Idle hands. Something must need doing." if me.wits >= 4 else "Nothing to do. Good."


# --- Bitten an den Hüter (19.12., fortress/pleas.gd) ----------------------------------------------------------------

func start_plea(why: String) -> void:
	if me.state == Resident.State.LIFE:
		me._stand_up()
	elif me.state in [Resident.State.WORK, Resident.State.HOME]:
		me.rotation.z = 0.0
	me.state = Resident.State.LIFE
	me._act = "plea"
	me._act_t = 0.0
	me.activity = "wants to speak with the Keeper"
	me.thought = why
	me._path.clear()


func end_plea() -> void:
	if me._act == "plea" and me.state == Resident.State.LIFE:
		me.routine._after_act()


## Geht zum Held und wartet dort, bis er antwortet (die Karte öffnet sich, sobald er vor ihm steht).
func _plea_step(delta: float, f: Node3D) -> void:
	var h := me.get_tree().get_first_node_in_group("player")
	if h == null:
		return
	var to: Vector3 = h.global_position - me.global_position
	to.y = 0.0
	if to.length() > 2.4:
		me._act_t -= delta
		if me._act_t <= 0.0 or me._path.is_empty():
			me._act_t = 0.6
			me._path_to(h.global_position - to.normalized() * 1.8)
		me._follow_path(delta, me._speed() * 1.15)
		return
	me.rotation.y = lerp_angle(me.rotation.y, atan2(to.x, to.z), minf(delta * 6.0, 1.0))
	f.pleas.on_arrived()


## Stimmung und Treue nach einer Bitte (Max: der Held bekommt nichts).
func keeper_bond(mood_d: float, loyal_d: float) -> void:
	me.mood = clampf(me.mood + mood_d, 0.0, 100.0)
	me.loyalty = clampf(me.loyalty + loyal_d, 0.0, 100.0)


## Ohne feste Arbeit (kein Gebäude, keine eingeteilte Zone, kein Träger)?
func _jobless() -> bool:
	return me.job == null and (me.zone_id == "" or me.auto_job) and not me.haul.porter


## Trägt er gerade etwas für das Dorf? Dann bringt er es erst weg (auch wenn die Arbeit oder die Nacht beginnt).
func _duty_busy() -> bool:
	return me._act.begins_with("duty") and (me.routine._own > 0 or _duty_made > 0)


func _duty_wood_step(delta: float) -> void:
	if _duty_phase == 2:
		_duty_deliver(delta)
		return
	var forest := me.get_tree().get_first_node_in_group("forest")
	if forest == null or typeof(me.routine._own_target) != TYPE_INT or not forest.has_wood(me.routine._own_target):
		me.routine._start_act("duty_wood")   # Baum leer: nächster (oder mit dem, was er hat, zum Lager)
		return
	if not me._follow_path(delta, me._speed()):
		return
	me._act_t += delta
	me.rotation.z = sin(me._act_t * 9.0) * 0.08
	if me._act_t >= Config.worker_gather_seconds / (me.efficiency() * me.skill_factor("holz")):
		me._act_t = 0.0
		me.train("holz", Config.worker_gather_seconds)
		if forest.take_one(me.routine._own_target):
			me.routine._own += 1
		if me.routine._own >= Config.duty_load:
			_duty_to_stock()


## Holt Getreide am Lagerplatz, kocht es an der Kochstelle (sonst am Lagerfeuer) und bringt den Brei zurück.
func _duty_cook_step(delta: float, f: Node3D) -> void:
	if _duty_phase == 2:
		_duty_deliver(delta)
		return
	if not me._follow_path(delta, me._speed()):
		return
	if _duty_phase == 0:
		me.routine._own = int(minf(Config.duty_load, f.amount("getreide")))
		if me.routine._own < 1:
			me.routine._after_act()
			return
		f.add_good("getreide", -me.routine._own)
		_duty_phase = 1
		var k: Node3D = null
		for b in f.buildings:
			if b.kind == "kitchen" and b.built and (k == null or b.global_position.distance_to(me.global_position) \
					< k.global_position.distance_to(me.global_position)):
				k = b
		me.activity = "Food is running short – cooking porridge" + ("" if k else " over the campfire")
		me._path_to(k.work_spot() if k else me._around(f.FIRE_POS, 1.6, 2.2))
		return
	me._act_t += delta
	me.rotation.z = sin(me._act_t * 6.0) * 0.05
	if me._act_t >= Config.kitchen_seconds / (me.efficiency() * me.skill_factor("handwerk")):
		me._act_t = 0.0
		me.train("handwerk", Config.kitchen_seconds)
		me.routine._own -= 1
		_duty_made += Config.kitchen_porridge
		if me.routine._own <= 0:
			_duty_to_stock()


func _duty_to_stock() -> void:
	me.rotation.z = 0.0
	_duty_phase = 2
	me._path_to(me._fort().stockpile.drop_spot(me._rng))


func _duty_deliver(delta: float) -> void:
	if not me._follow_path(delta, me._speed()):
		return
	var f := me._fort()
	var what: String = {"duty_wood": "wood for the fire", "duty_cook": "porridge", "duty_food": "food for the stores"}[me._act]
	var n := _duty_made if me._act == "duty_cook" else me.routine._own
	_duty_drop()
	me._number("+%d %s" % [n, what], Color(1, 0.75, 0.45) if me._act == "duty_wood" else Color(0.5, 1, 0.85))
	me.mood = maxf(me.mood - Config.duty_mood, 0.0)
	me.accomplish(Config.pride_free)
	me.routine._after_act()


## Was er für das Dorf trägt, kommt ins Lager (Holz, Gesammeltes, gekochter Brei und ungekochtes Getreide).
func _duty_drop() -> void:
	var f := me._fort()
	match me._act:
		"duty_wood": f.add_good("holz", me.routine._own)
		"duty_food": f.add_good("pilze", me.routine._own)
		"duty_cook":
			f.add_good("brei", _duty_made)
			f.add_good("getreide", me.routine._own)
	me.routine._own = 0
	_duty_made = 0
	_duty_phase = 0
