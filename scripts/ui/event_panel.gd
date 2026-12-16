## Ereignisse mit Entscheidungen (v0.3).
## Alle paar Minuten (nicht während Belagerung oder Vorzeichen) geschieht etwas in der Festung:
## ein kranker Fremder vor dem Tor, ein Streit, ein Bewohner will Verwandte suchen …
## Das Spiel pausiert, zwei Antworten stehen zur Wahl – jede hat ihren Preis.
extends Control

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node
@export var touch_controls: Control

var time_left := 0.0               # s bis zum nächsten Ereignis (wird gespeichert)
var _box: VBoxContainer
var _rng := RandomNumberGenerator.new()
var _last := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	add_to_group("events")
	visible = false
	_rng.randomize()
	time_left = Config.event_first
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_box = VBoxContainer.new()
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.offset_left = 36
	_box.offset_right = -36
	UiStyle.keep_in_column(_box, 36)
	_box.offset_top = 200
	_box.offset_bottom = -60
	_box.add_theme_constant_override("separation", 26)
	add_child(_box)


func _process(delta: float) -> void:
	if get_tree().paused or visible:
		return
	if not player.is_alive() or not fortress.is_fire_burning() or siege.active or siege.omen_active():
		return
	if fortress.residents.is_empty():
		return
	time_left -= delta
	if time_left > 0.0:
		return
	time_left = Config.event_interval * _rng.randf_range(0.8, 1.25)
	if player.madness.value >= Config.madness_event_threshold:
		time_left *= 0.6   # der Wahn drängt öfter zu Entscheidungen
	var ev := _pick()
	if not ev.is_empty():
		_show(ev)


## Ein passendes Ereignis würfeln (nicht zweimal dasselbe hintereinander).
func _pick() -> Dictionary:
	var list := []
	var ids := ["stranger", "kin", "hunger", "heretic", "prayer"]   # „Streit am Feuer“ entfernt (elfter Chat), Amulett-Fund (28. Chat)
	if player.madness.value >= Config.madness_event_threshold:
		ids = MAD_EVENTS   # komplett wahnsinnig: nur noch die Entscheidungen des Wahns
	for id in ids:
		if id == _last:
			continue
		var ev := _build(id)
		if not ev.is_empty():
			list.append(ev)
	if list.is_empty():
		return {}
	var ev: Dictionary = list[_rng.randi() % list.size()]
	_last = ev["id"]
	return ev


func _home_residents() -> Array:
	return fortress.residents.filter(func(r): return (r.state == 0 or r.state == 9) and not r.is_child())


func _any(arr: Array) -> Node3D:
	return arr[_rng.randi() % arr.size()] if not arr.is_empty() else null


## Ereignis zusammenbauen: Titel, Text, zwei Antworten [Knopf, Hinweis, Folge].
func _build(id: String) -> Dictionary:
	var home := _home_residents()
	if id in MAD_EVENTS:
		return _build_mad(id)
	match id:
		"stranger":
			if not fortress.has_room():
				return {}
			return {"id": id, "title": "A Stranger at the Gate",
				"text": "A gaunt man knocks at the gate. He coughs blood into his sleeve.",
				"a": ["Take him in", "+1 resident (sickly) – he may infect others", _stranger_in],
				"b": ["Turn him away", "The residents watch. Mood drops", _stranger_out]}
		"kin":
			var r := _any(home)
			if r == null:
				return {}
			return {"id": id, "title": "The Search",
				"text": "%s believes their sister is still alive – somewhere in the forest – and wants to search for her alone." % r.res_name,
				"a": ["Let them go", "Uncertain: back with company, alone – or never", _kin_go.bind(r)],
				"b": ["Forbid it", "%s loses all hope (mood drops sharply)" % r.res_name, _kin_stay.bind(r)]}
		"hunger":
			if fortress.food >= fortress.residents.size() * 1.5:
				return {}
			return {"id": id, "title": "Empty Stores",
				"text": "The stores are nearly gone. The residents look at you.",
				"a": ["Cut rations", "3 minutes of half rations – everyone goes hungry", _ration],
				"b": ["Keep sharing fairly", "Food gets scarcer, but the people are grateful", _share]}
		"quarrel":
			if home.size() < 2:
				return {}
			home.shuffle()
			var a: Node3D = home[0]
			var b: Node3D = home[1]
			return {"id": id, "title": "Quarrel by the Fire",
				"text": "%s accuses %s of hoarding wood. Everyone awaits your word." % [a.res_name, b.res_name],
				"a": ["Side with %s" % a.res_name, "%s is pleased, %s is hurt" % [a.res_name, b.res_name], _side.bind(a, b)],
				"b": ["Rebuke them both", "Both are angry, the others value order", _scold.bind(a, b)]}
		"heretic":
			var cands: Array = fortress.residents.filter(func(x): return not x.has_trait("prediger"))
			var r := _any(cands)
			if r == null or fortress.residents.size() < 4:
				return {}
			return {"id": id, "title": "A Preacher of Darkness",
				"text": "%s whispers by the fire: the darkness spares those who keep the fire small. Some are listening." % r.res_name,
				"a": ["Banish %s" % r.res_name, "−1 resident, the others are shaken", _banish.bind(r)],
				"b": ["Let it be", "Doubt spreads – in you too (+10 madness)", _tolerate]}
		"prayer":
			if player.madness.value < 50.0 or fortress.spendable("food") < 5:
				return {}
			return {"id": id, "title": "A Prayer for the Hero",
				"text": "The residents have seen your eyes. They want to pray for you – and sacrifice food.",
				"a": ["Accept", "−25 madness, −5 food", _pray],
				"b": ["Decline", "They feel rejected (mood drops)", _refuse_prayer]}
	return {}


func _show(ev: Dictionary) -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	var mad: bool = ev.get("mad", false)
	for c in _box.get_children():
		c.queue_free()
	if mad:
		_box.add_child(UiStyle.label("The Madness Speaks", 26, Color(0.8, 0.5, 1.0, 0.8)))
	_box.add_child(UiStyle.label(ev["title"], 44, Color(0.85, 0.45, 1.0) if mad else Color(1, 0.75, 0.45)))
	_box.add_child(UiStyle.label(ev["text"], 28, Color(1, 1, 1, 0.9)))
	for k in ["a", "b"]:
		var opt: Array = ev[k]
		var col := Color(0.9, 0.7, 0.45) if k == "a" else Color(0.6, 0.7, 0.9)
		if mad:
			col = Color(0.85, 0.2, 0.25) if k == "a" else Color(0.6, 0.15, 0.45)
		var btn := UiStyle.button("%s\n%s" % [opt[0], opt[1]], col, 26, Vector2(0, 170))
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(_answer.bind(opt[2]))
		_box.add_child(btn)


func _answer(effect: Callable) -> void:
	visible = false
	get_tree().paused = false
	effect.call()
	fortress._assign_jobs()


func _toast(t: String) -> void:
	get_tree().call_group("hud", "toast", t, 4.0)


# --- Folgen ---------------------------------------------------------------------

func _stranger_in() -> void:
	var r: Node3D = fortress._add_resident(Vector3(0, 0, -9.5), fortress.new_identity(["kraenklich"]))
	_toast("%s is one of you now." % r.res_name)
	if _rng.randf() < 0.3:
		var others: Array = fortress.residents.filter(func(x): return x != r)
		others.shuffle()
		for o in others.slice(0, 2):
			o.hp *= 0.5
			o.mood = maxf(o.mood - 10.0, 0.0)
		_toast("The cough spreads …")


func _stranger_out() -> void:
	fortress.mood_shock(-8.0)
	for r in fortress.residents:
		if r.has_trait("prediger"):
			r.mood = maxf(r.mood - 10.0, 0.0)
	_toast("At some point the knocking stops.")


func _kin_go(r: Node3D) -> void:
	if is_instance_valid(r) and fortress.residents.has(r):
		fortress.send_away(r, 90.0)


func _kin_stay(r: Node3D) -> void:
	if is_instance_valid(r):
		r.mood = maxf(r.mood - 30.0, 0.0)
		_toast("%s stares silently into the fire." % r.res_name)


func _ration() -> void:
	fortress.ration_t = 180.0
	fortress.mood_shock(-5.0)
	_toast("The bowls stay half empty.")


func _share() -> void:
	fortress.mood_shock(4.0)
	_toast("No one is favored.")


func _side(a: Node3D, b: Node3D) -> void:
	if is_instance_valid(a):
		a.mood = minf(a.mood + 10.0, 100.0)
	if is_instance_valid(b):
		b.mood = maxf(b.mood - 25.0, 0.0)


func _scold(a: Node3D, b: Node3D) -> void:
	for r in fortress.residents:
		if r == a or r == b:
			r.mood = maxf(r.mood - 10.0, 0.0)
		else:
			r.mood = minf(r.mood + 3.0, 100.0)


func _banish(r: Node3D) -> void:
	if is_instance_valid(r) and fortress.residents.has(r):
		fortress.remove_resident(r, "%s was banished into the darkness." % r.res_name)
		fortress.mood_shock(-5.0)


func _tolerate() -> void:
	var list: Array = fortress.residents.duplicate()
	list.shuffle()
	for r in list.slice(0, 3):
		r.mood = maxf(r.mood - 15.0, 0.0)
	player.madness.add(10.0)


func _pray() -> void:
	player.madness.add(-25.0)
	fortress.food = maxf(fortress.food - 5.0, 0.0)
	_toast("Their singing calms you.")


func _refuse_prayer() -> void:
	fortress.mood_shock(-5.0)



# --- Entscheidungen des Wahns (ab Config.madness_event_threshold) ---------------------
# Nur zwei Antworten – und beide sind schlecht. Das ist der Wahn des Hüters.

const MAD_EVENTS := ["mad_theft", "mad_stare", "mad_poison", "mad_sacrifice", "mad_whisper"]


func _build_mad(id: String) -> Dictionary:
	var r := _any(fortress.residents)
	if r == null:
		return {}
	match id:
		"mad_theft":
			return {"id": id, "mad": true, "title": "The Thief",
				"text": "%s took wood from the fire. You saw it. You're certain." % r.res_name,
				"a": ["Kill %s at once" % r.res_name, "Quiet and quick. The others find the body in the morning", _mad_kill.bind(r, false)],
				"b": ["Execute them before everyone", "So that everyone sees. The fear runs deep", _mad_kill.bind(r, true)]}
		"mad_stare":
			return {"id": id, "mad": true, "title": "The Stare",
				"text": "%s is staring at you. %s knows. Knows everything." % [r.res_name, r.res_name],
				"a": ["Drive %s into the darkness" % r.res_name, "Without light. No one comes back from there", _mad_banish.bind(r)],
				"b": ["Send them for wood without a lantern", "Maybe %s comes back. Maybe not" % r.res_name, _mad_errand.bind(r)]}
		"mad_poison":
			return {"id": id, "mad": true, "title": "Poison",
				"text": "The voices say: something in storage is poisoned. You can smell it.",
				"a": ["Throw the wood into the dark", "Half the wood is gone", _mad_poison.bind("wood")],
				"b": ["Burn the food", "Half the food is gone", _mad_poison.bind("food")]}
		"mad_sacrifice":
			return {"id": id, "mad": true, "title": "The Sacrifice",
				"text": "The darkness demands blood. It won't fall silent until it gets it.",
				"a": ["Sacrifice %s" % r.res_name, "One life – and for a while it goes quiet inside you (−20 madness)", _mad_sacrifice_res.bind(r)],
				"b": ["Give your own blood", "−15 max health, forever", _mad_sacrifice_self]}
		"mad_whisper":
			var list: Array = fortress.residents.duplicate()
			if list.size() < 2:
				return {}
			list.shuffle()
			var a: Node3D = list[0]
			var b: Node3D = list[1]
			return {"id": id, "mad": true, "title": "Conspiracy",
				"text": "%s and %s are whispering. About you. About the fire." % [a.res_name, b.res_name],
				"a": ["Lock them both up, without food", "They won't forget – no one will forget", _mad_lockup.bind(a, b)],
				"b": ["Kill one of them", "The other will stay silent. Forever", _mad_kill.bind(a, true)]}
	return {}


func _mad_kill(r: Node3D, public: bool) -> void:
	if not is_instance_valid(r) or not fortress.residents.has(r):
		return
	if public:
		fortress.kill_resident("%s was executed before everyone.", r)
		fortress.mood_shock(-15.0)
	else:
		fortress.kill_resident("%s was killed in their sleep.", r)
		fortress.mood_shock(-6.0)
	_toast("The fire crackles. No one says a word.")


func _mad_banish(r: Node3D) -> void:
	if is_instance_valid(r) and fortress.residents.has(r):
		fortress.graves.append([r.res_name, "%s was driven into the darkness." % r.res_name])
		fortress.update_graves()
		fortress.remove_resident(r, "%s was driven into the darkness." % r.res_name, true)


func _mad_errand(r: Node3D) -> void:
	if is_instance_valid(r) and fortress.residents.has(r):
		r.mood = maxf(r.mood - 30.0, 0.0)
		if _rng.randf() < 0.6:
			fortress.graves.append([r.res_name, "%s didn't come back without a lantern." % r.res_name])
			fortress.update_graves()
			fortress.remove_resident(r, "%s went into the forest without a lantern – and never returned." % r.res_name, true)
		else:
			r.hp = 1.0
			_toast("%s comes back. Bleeding. Empty-handed." % r.res_name)


func _mad_poison(kind: String) -> void:
	if kind == "wood":
		fortress.wood = maxf(1.0, floorf(fortress.wood / 2.0))
		_toast("The wood vanishes into the darkness.")
	else:
		fortress.food = floorf(fortress.food / 2.0)
		_toast("The stench of burnt mushrooms hangs over the fortress.")
	fortress.mood_shock(-8.0)


func _mad_sacrifice_res(r: Node3D) -> void:
	if is_instance_valid(r) and fortress.residents.has(r):
		fortress.kill_resident("%s was sacrificed to the darkness.", r)
		fortress.mood_shock(-12.0)
		player.madness.add(-20.0)


func _mad_sacrifice_self() -> void:
	player.bonus_hp -= 15.0
	player.health = minf(player.health, player.max_hp())
	player.hurt_flash = 0.35
	_toast("You cut deep. The voices drink.")


func _mad_lockup(a: Node3D, b: Node3D) -> void:
	for r in [a, b]:
		if is_instance_valid(r):
			r.mood = 0.0
			r.hp = maxf(r.hp * 0.4, 1.0)
	fortress.mood_shock(-10.0)
	_toast("Behind the door, at some point, it goes quiet.")
