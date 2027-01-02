## The Lantern Road (2.1., Max: „Intro und Talg zusammen“): der Anfang der ersten Nacht, von Laterne zu Laterne bis zum Feuer im Dorf.
## Entwurf: https://claude.ai/artifact/NzfZ3wBxcWCqwtFSDSb8M1
## Jede Laterne ist ein Kapitel und bringt dem Helden eins vom Skillsystem bei, im Kampf: ein Skill · zwei werden zur Combo · Dash ·
## Wahl und Reihenfolge · Modifikator · Ernte mit dem eigenen Build · einmal Daybreak · heim, die Laternen gehen an.
## - Die Straße steht als Grat im Nichts (eigenes Feld über Unmaking.lay). Regel: Erst wird die Flamme klein, dann geht sie aus, dann
##   erst bricht der Boden (_dies, _crack_step). Nie unter dem Helden.
## - _tell läuft als eine Geschichte durch; sie ruht, solange das Spiel steht oder der Held tot ist (tick).
## - Gespeichert wird je Kapitel aus SAVES im Erbe („road“); wer aufhört, setzt dort wieder an (ui/main_menu.gd).
## - Der Tod kostet nichts: Er steht ein Stück weiter hinten wieder auf, wer ihn schlug, sucht ihn neu.
class_name FirstRoad
extends Node3D

signal tick

enum { KETTLE, STRIKE, ARROW, EDDA, ORDER, FUSE, HARVEST, HOME, DONE }
const SAVES := [ARROW, EDDA, ORDER, FUSE, HOME, DONE]
## Je Kapitel: [Held steht bei s, Rand der Welt bei s, brennende Laternen]
const SCENE := [[184, 206, [15, 11, 8, 7, 5]], [178, 186, [14, 11, 8, 7, 5]], [147, 171, [11, 8, 7, 5]], [115, 139, [8, 7, 5]],
		[98, 103, [7, 5]], [75, 90, [5]], [73, 90, [5]], [73, 84, [5]], [2, 84, [0, 1, 2, 3, 4]]]
const LAMPS := 16
const HALF := 9.0                  # halbe Breite des Grats
const CELL := 2.0
const FROM := Vector2(-116, -206)
const SIZE := Vector2i(74, 101)
const BACK := 5.5                  # so weit bleibt der Rand mindestens hinter dem Helden
const CRACK := 1.9                 # s, bis der Boden gefallen ist
const WAVES := [50, 70, 90]        # Ernte
const SHOUT := Vector3(0, 1.2, 0)

var chapter := KETTLE
var cards: Array[String] = []      # diese Karten zeigt der Stufenaufstieg
var bar_open := false              # darf er die Leiste schon umbauen?
var brim := 0.0                    # so voll ist seine Laterne mit Talg (0 … 1)
var lamps: Array[RoadLamp] = []
var walkers: Array[RoadFolk] = []  # gehen mit ihm
var guests: Array = []             # wer sie sind: am Morgen gehören sie zum Dorf
var _night: FirstNight
var _hero: Node3D
var _main: Node
var _keepers := {}                 # Laterne -> wer dort bleibt
var _foes: Array = []
var _near_t := 0.0
var _last := Vector3.ZERO          # hier fiel der letzte Gegner
var _dashed := false
var _t := 0.0
var _dt := 0.0
var _edge := 0.0                   # Rand der Welt (m vom Tor) …
var _want := 0.0                   # … dahin soll er
var _next := 0.0
var _crack := -1.0                 # >= 0: der Boden bricht gerade
var _along := PackedFloat32Array() # je Gitterpunkt: m vom Tor …
var _beside := PackedFloat32Array()# … und m hinter dem Seitenrand
var _limit := 0.0                  # weiter voraus lässt ihn das Dunkel noch nicht
var _warn := 0.0                   # so lange, bis ihn wieder jemand zurückruft
var _sob_t := 4.0                  # so lange, bis wieder einer weint
var _horde: Horde


func begin(night: FirstNight, saved: Dictionary) -> void:
	_night = night
	_main = night.get_parent()
	_hero = _main.get_node("Player")
	_hero.dashed.connect(func(): _dashed = true)
	chapter = int(saved.get("chapter", KETTLE))
	var bar: Node = _hero.skill_bar
	_set_bar(saved.get("slots", ["sickle", "", ""]))
	bar.levels = {}
	for k in saved.get("levels", {"sickle": 1}):
		bar.levels[k] = int(saved.get("levels", {"sickle": 1})[k])
	bar.stash.assign(saved.get("stash", []))
	_hero.level = int(saved.get("level", 1))
	_hero.xp = int(saved.get("xp", 0))
	_hero.health = _hero.max_hp()
	bar_open = chapter > ORDER
	for i in LAMPS:
		var l := RoadLamp.new()
		add_child(l)
		l.transform = LanternRoad.lamp_at(i)
		l.lit = i in SCENE[chapter][2]
		l.visible = LanternRoad.STEP * (i + 1) < SCENE[chapter][1]
		lamps.append(l)
	_people()
	_survey()
	_edge = SCENE[chapter][1]
	_want = _edge
	if chapter < DONE:
		_lay(_field(_edge), _field(_edge))
	_hero.global_position = LanternRoad.at(SCENE[chapter][0])
	_hero.unstick()
	_hero.camera_rig.global_position = _hero.global_position
	_hero.lantern.fuel = _hero.lantern._max() * 0.3
	_tell()


func _tell() -> void:
	while chapter < DONE:
		if chapter in SAVES:
			_save()
			_hero.heal(_hero.max_hp())
		await [_kettle, _strike, _arrow, _edda, _order, _fuse, _harvest, _homeward][chapter].call()
		chapter = mini(chapter + 1, DONE)


func _save() -> void:
	var save := get_tree().get_first_node_in_group("save")
	var bar: Node = _hero.skill_bar
	var e: Dictionary = save.erbe()
	e["road"] = {"chapter": chapter, "level": _hero.level, "xp": _hero.xp, "slots": bar.slots, "stash": bar.stash, "levels": bar.levels}
	save.erbe_write(e)


# --- Kapitel -------------------------------------------------------------------------------------------------------

func _kettle() -> void:
	var start := _hero.global_position
	_limit = 172.0
	await _until(func(): return _hero.global_position.distance_to(start) > 1.2, "Move", func(): return _hero.global_position + Vector3(1.6, 0, 1.6), "W A S D", 3.0)
	walkers[0].say("Mine is out. Fill it, please. My hands won't hold still.")
	var l := lamps[14]
	_night.place = _night._ort(l.global_position, "Fill the lamp", 1.6, 2.8, "Interact", func():
		_night._drop_place()
		l.lit = true
		EmberStream.release(_hero, _hero.global_position + Vector3(0, 1, 0), 0, Vector3.ZERO, l, true)
		Sfx.play("pour", 0.0, 0.05)
		Sfx.play_at("ignite", l.global_position, 0.0, 0.0))
	await _until(func(): return l.lit, "Fill the lamp", func(): return l.global_position + Vector3(0, 1.4, 0), "", 2.0)
	await _pause(0.8)
	walkers[0].say("Nineteen burned yesterday. Count them now.")
	await _pause(3.4)
	_keepers[15].say("It's empty. It's empty. Oh God, please.")
	await _dies(15, 186)
	walkers[0].say("Don't look back. Walk.")
	_limit = 158.0
	await _until(func(): return _s() < 172.0, "Walk on", _ahead)


func _strike() -> void:
	_limit = 158.0
	await _until(func(): return _s() < 172.5, "Walk on", _ahead)
	_spawn(3, _spot(6.0))
	await _until(_cleared, "Go close. It strikes on its own", func(): return _hero.global_position + Vector3(0, 2.6, 0), "", 6.0)
	walkers[0].say("More. Listen.")
	await _pause(1.4)
	_spawn(8, _spot(7.0))
	await _until(_cleared)
	await _pause(0.8)
	await _dies(14, 171)
	walkers[0].say("You filled that one. It lasted a prayer.")
	_limit = 112.0
	await _until(func(): return _s() < 150.0, "Walk on", _ahead)


func _arrow() -> void:
	var at := lamps[10].global_position + Vector3(-1.2, 0, 1.4)
	_limit = 112.0
	_keepers[11].say("Lem went on to light the next one. It never came on.")
	var got := [_hero.skill_bar.owns("bow")]
	if not got[0]:
		LootDrop.place(_main, at + Vector3(0.9, 0, 0.5), RoadLamp.PALE, "Light Arrow", "heart", "", func() -> String:
			_hero.skill_bar.add_skill("bow")
			got[0] = true
			return "Light Arrow")
	await _until(func(): return _s() < 138.0 or got[0], "Walk on", _ahead)
	walkers[0].say("Lem. Oh, Lem.")
	walkers[0].sob()
	await _until(func(): return got[0], "Take it", func(): return at + Vector3(0.9, 0, 0.5), "", 3.0)
	walkers[0].say("Take it. He has no more use for it.")
	await _pause(1.0)
	for i in 12:                   # in einer Reihe die Straße herauf
		_spawn(1, LanternRoad.at(_s() - 7.0 - i * 1.0, 0.5 if i % 2 else -0.5), 0.2, i == 0)
	await _until(_cleared)
	await _pause(1.0)
	_join(11)
	walkers[1].say("Mine is going too. I won't die for a lamp.")
	await _dies(11, 139)
	await _until(func(): return _s() < 117.0, "Walk on", _ahead)


func _edda() -> void:
	var edda: RoadFolk = _keepers[8]
	lamps[8].fat = 0.14
	_limit = 92.0
	await _until(func(): return _s() < 113.0, "Walk on", _ahead)
	edda.say("Mine is dry. There is no more. There is no more anywhere.")
	await _pause(3.2)
	_dashed = false
	_spawn(1, _spot(7.0), 0.0, true, FirstNight.LOST_SCRIPT)
	await _until(_cleared, "Dash", func(): return null if _dashed or _foes.is_empty() or _foes[0].global_position.distance_to(_hero.global_position) > 6.0 else _knob("dash"), "Space", 0.0)
	EmberStream.release(_hero, _last + SHOUT, 0, Vector3.ZERO, edda, true)
	lamps[8].fat = 0.4
	await _pause(1.0)
	edda.say("Look how it runs. Like candle fat. That is what they are.")
	await _pause(4.4)
	walkers[1].say("Then come with us, Edda.")
	await _pause(3.0)
	edda.say("Go. I will stay with mine.")
	await _until(func(): return _s() < 100.5, "Walk on", _ahead)
	await _dies(8, 103)
	walkers[1].say("Edda!")
	walkers[1].sob()
	await _pause(2.0)


func _order() -> void:
	var corvin: RoadFolk = _keepers[7]
	var bar: Node = _hero.skill_bar
	_limit = 84.0
	await _until(func(): return _hero.global_position.distance_to(lamps[7].global_position) < 7.0 and _s() > 90.0, "Rest in the light", func(): return lamps[7].global_position)
	if _hero.level < 2:
		await _level_up(7, ["new:bell", "new:ember", "new:hook"])
		var fresh: String = bar.slots.filter(func(k): return not k in ["sickle", "bow", ""])[0]
		_set_bar(["sickle", fresh, "bow"])   # dazwischen: So reißt die Combo, die er schon kennt
	corvin.say("No. It stands between them. What comes first wakes what comes next.")
	bar_open = true
	await _rebuild(func(): return range(bar.slots.size()).filter(func(i): return not bar.combo_at(i).is_empty()).size() > 1, "Put it first", 20.0)
	corvin.say("There. Now they will hear you coming.")
	await _until(func(): return _s() < 87.0, "Walk on", _ahead)
	Sfx.play("howl", 2.0, 0.05)
	await _pause(0.8)
	for i in 20:                   # von allen Seiten
		var p := _hero.global_position + Vector3(0, 0, 8.0).rotated(Vector3.UP, TAU * i / 20.0)
		_spawn(1, p if Unmaking.lost_at(p) < -1.0 else _spot(7.0), 0.5, false)
	await _until(_cleared)
	await _pause(0.6)
	corvin.say("Go on. I'll hold it until you are through.")
	await _pause(2.4)
	await _dies(7, 90)
	_limit = 62.0
	await _until(func(): return _hero.global_position.distance_to(lamps[5].global_position) < 7.0, "Walk on", _ahead)


func _fuse() -> void:
	var bar: Node = _hero.skill_bar
	_limit = 62.0
	if _hero.level < 3:
		await _level_up(5, ["new:kindle", "new:echo", "new:splinter"])
	walkers[1].say("You carry four now. You have room for three.")
	await _rebuild(func(): return bar.slots.any(SkillData.is_modifier), "Make room for it", 14.0)
	walkers[0].say("Two kettles. That is all there is between here and the wall.")
	await _pause(4.2)
	walkers[1].say("They are full of it. Every one of them. And out there are hundreds.")
	_limit = -99.0
	await _until(func(): return _hero.global_position.distance_to(LanternRoad.HOLLOW) < 8.0, "Off the road", func(): return LanternRoad.HOLLOW, "", 2.5)


func _harvest() -> void:
	_horde = Horde.new()
	_horde.aggro = 99.0
	_main.get_node("Enemies").add_child(_horde)
	_horde.setup(_night._gate, _hero)
	await _until(func(): return not _horde._next.is_empty())
	var wave := 0
	while _hero.combat.ult_cooldown_left() <= 0.0:
		if _horde.count() < (10 if brim < 1.0 else 24):   # ist sie voll, hören sie nicht auf, bis er Licht macht
			Sfx.play("howl", 5.0, 0.05)
			await _climb(WAVES[mini(wave, 2)] if brim < 1.0 else 20)
			wave += 1
			if wave == 1:
				walkers[1].say("Bring us all of them!")
		if brim >= 1.0:
			_night._hint.show_at("Daybreak", func(): return _knob("ult"), "U")
		await tick
	_night._hint.word = ""
	await _dawn()


## n Kriecher klettern ringsum über den Rand, dann brechen sie los.
func _climb(n: int) -> void:
	_horde.waiting = true
	for i in n * 3:
		var p := LanternRoad.HOLLOW + Vector3(0, 0, randf_range(8.0, 14.5)).rotated(Vector3.UP, randf() * TAU)
		if Unmaking.lost_at(p) > -0.5 or not _horde.open_at(p) or p.distance_to(_hero.global_position) < 5.0:
			continue
		var m: Horde.Member = Horde.Member.new()
		m.player = _hero
		_main.get_node("Enemies").add_child(m)
		m.xp = 0
		m.global_position = p
		_horde.add(m, p)
		n -= 1
		if n <= 0:
			break
		if i % 3 == 0:
			await tick
	await _pause(0.5)
	_horde.charge()


## Ein paar Sekunden lang ist es Tag, und alles ist wieder da, was das Dunkel genommen hat.
func _dawn() -> void:
	var here := _field(_edge)
	Moments.dawn = 0.2             # die Lichtkante zieht über das Land …
	Sfx.play("stingdawn", 0.0, 0.0)
	_lay(here, _whole())
	await _sweep(0.0, 1.0, 1.1)
	await _pause(Config.ult_time - 2.2)
	_horde.finish()
	create_tween().tween_method(func(x: float) -> void: Moments.dawn = x, Moments.dawn, 0.0, 2.4)   # … und weicht zurück
	await _sweep(1.0, 0.0, 2.6)
	_lay(here, here)


func _homeward() -> void:
	brim = 1.0
	_want = 84.0
	walkers[0].say("Enough. That is enough. Home, before the rest wake.")
	await _until(func(): return LanternRoad.locate(_hero.global_position).y < 4.0, "Back to the road", func(): return LanternRoad.at(66.0), "", 2.0)
	for i in range(4, -1, -1):     # jede geht an, wenn er kommt, jede einen Ton höher
		var l := lamps[i]
		await _until(func(): return _s() < LanternRoad.STEP * (i + 1) + 4.0, "Bring it home", _ahead)
		l.lit = true
		EmberStream.release(_hero, _hero.global_position + Vector3(0, 1, 0), 0, Vector3.ZERO, l, true)
		Sfx.play("ignite", -4.0, 0.05)
		Sfx.play("chime", 0.0, 0.0, Sfx.note(4 - i))
	var fire: Node3D = _night._fire
	_night.place = _night._ort(fire.global_position, "Pour it into the fire", 2.0, 4.2, "Interact", _night._kindle)
	await _until(func(): return _night.step > FirstNight.ROAD, "Pour it into the fire", func(): return fire.global_position + Vector3(0, 0, 2.4) if _hero.global_position.z > -11.0 else _night._gate.global_position, "", 2.0)
	chapter = DONE
	_save()
	await _pause(1.0)
	_lay(_field(_edge), _whole())   # das Feuer holt das Land zurück
	await _sweep(0.0, 1.0, 4.0)
	Unmaking.it._redraw()


# --- Bausteine der Geschichte ----------------------------------------------------------------------------------------

func _pause(s: float) -> void:
	var end := _t + s
	while _t < end:
		await tick


## Warten, bis done gilt. Ist es nach s Sekunden nicht von allein geschehen, steht das Wort an der Sache (at: null = gerade nicht).
func _until(done: Callable, word := "", at := Callable(), key := "", s := 5.0) -> void:
	var from := _t
	while not done.call():
		if word != "" and _t - from > s:
			if at.call() == null:
				_night._hint.word = ""
			else:
				_night._hint.show_at(word, at, key)
		await tick
	_night._hint.word = ""


## Die Flamme wird klein, geht aus, dann bricht der Boden bis s.
func _dies(i: int, s: float) -> void:
	var l := lamps[i]
	while l.fat > 0.03:
		l.fat -= _dt / 3.2
		await tick
	l.lit = false
	Sfx.play_at("snuff", l.global_position, 4.0, 0.06)
	await _pause(0.9)
	_want = s
	await _until(func(): return l._fall > 0.6)


## Glut aus der Laterne: genug für die nächste Stufe, mit genau diesen Karten.
func _level_up(i: int, list: Array[String]) -> void:
	cards = list
	var had: int = _hero.skill_bar.levels.size()
	var n: int = _hero.xp_for_next_level() - _hero.xp
	_hero.gain_xp(n)
	get_tree().call_group("hud", "xp_sent", n)
	EmberStream.release(_hero, lamps[i].flame_pos(), n)
	await _until(func(): return _hero.skill_bar.levels.size() > had)
	cards = []


## Die Leiste umbauen: bis done gilt, oder s Sekunden, nachdem er es versucht hat.
func _rebuild(done: Callable, word: String, s: float) -> void:
	var editor: Control = _main.get_node("UI/BarEditor")
	var end := [INF]
	editor.visibility_changed.connect(func():
		end[0] = _t + s
		_night._hint.visible = not editor.visible)
	await _until(func(): return done.call() or _t > end[0], word, _bar_knob, "Q", 2.5)


func _bar_knob() -> Vector2:
	var b: Control = _main.get_node("UI/BarToggle")
	return b.position + Vector2(b.size.x * 0.5 + 40.0, -70.0)


## Dorthin zeigt ein Hinweis auf einen runden Knopf; am PC steht er neben dem Helden.
func _knob(what: String) -> Variant:
	var touch: Control = _main.get_node("UI/TouchControls")
	return touch.button_center(what) - Vector2(0, 100) if UiStyle.is_phone() else _hero.global_position + Vector3(1.6, 0, 1.6)


func _ahead() -> Vector3:
	return LanternRoad.at(maxf(_s() - 9.0, 0.0))


## m vom Tor
func _s() -> float:
	return LanternRoad.locate(_hero.global_position).x


func _set_bar(list: Array) -> void:
	_hero.skill_bar.slots.assign(list)
	_hero.skill_bar.reset_cycle()


# --- Die Leute -------------------------------------------------------------------------------------------------------

func _people() -> void:
	for i in 2:
		guests.append(_night._fort.new_identity())
	var looks := guests.map(func(d): return ResidentData.look(d["name"], d["traits"], false))
	if chapter == KETTLE:
		_keep(15, "aengstlich_m")
	if chapter <= ARROW:
		var lem := RoadFolk.make(self, "flink_m", lamps[10].global_position + Vector3(-1.2, 0, 1.4))
		lem.lie()
		lem.rotation.y = 0.9
		_keepers[10] = lem
		_keep(11, looks[1])
	if chapter <= EDDA:
		_keep(8, "kraenklich_w")
	if chapter <= ORDER:
		_keep(7, "zaeh_m")
	for look in looks.slice(0, 1 if chapter <= ARROW else 2):
		walkers.append(RoadFolk.make(self, look, LanternRoad.at(SCENE[chapter][0] + 2.0, 1.2 if walkers.is_empty() else -1.4)))


func _keep(i: int, look: String) -> void:
	var l := lamps[i].global_position
	var mid := LanternRoad.at(LanternRoad.STEP * (i + 1))
	var f := RoadFolk.make(self, look, l + (mid - l).normalized() * 1.1)
	f.eyes = l
	f.pose = "Interact"
	_keepers[i] = f


func _join(i: int) -> void:
	_keepers[i].pose = ""
	_keepers[i].eyes = Vector3.INF
	walkers.append(_keepers[i])
	_keepers.erase(i)


## Sie gehen hinter ihm; wird gekämpft, bleiben sie zurück; beim Feuer stellen sie sich darum.
func _folk_step(delta: float) -> void:
	var fight := not _foes.is_empty()
	_sob_t -= 0.0 if fight else delta
	if _sob_t <= 0.0:
		_sob_t = randf_range(6.0, 11.0)
		var near := _keepers.keys().filter(func(i): return i != 10 and _keepers[i].global_position.distance_to(_hero.global_position) < 18.0)
		if not near.is_empty():    # Lem weint nicht mehr
			_keepers[near.pick_random()].sob()
	for i in walkers.size():
		var w := walkers[i]
		if _night.step > FirstNight.ROAD:
			w.goal = _night._fire.global_position + [Vector3(-3.4, 0, 2.6), Vector3(3.5, 0, 2.4)][i]
			w.eyes = _night._fire.global_position
		else:
			var s: float = LanternRoad.STEP * 6 + 1.0 if chapter == HARVEST else minf(_s() + (8.0 if fight else 2.6 + 1.7 * i), _edge - 3.0)
			w.goal = LanternRoad.at(s, [1.3, -1.5][i])
			w.eyes = _hero.global_position
		w.pace = 3.0 if w.global_position.distance_to(w.goal) < 2.5 else 6.4


# --- Gegner ----------------------------------------------------------------------------------------------------------

## EP gibt es nur bis kurz vor der nächsten Stufe; den Rest schenkt die Laterne (_level_up).
func _spawn(n: int, at: Vector3, wide := 2.2, loud := true, script: Script = FirstNight.CRAWLER) -> void:
	if loud:
		Sfx.play_at("howl", at, -4.0, 0.1)
	for i in n:
		var e: EnemyBase = script.new()
		e.player = _hero
		_main.get_node("Enemies").add_child(e)
		e.global_position = at + Vector3(randf_range(-wide, wide), 0, randf_range(-wide, wide))
		var room: int = _hero.xp_for_next_level() - 1 - _hero.xp - _foes.reduce(func(sum, f): return sum + f.xp, 0)
		e.xp = clampi(e.xp, 0, room)
		e.rise()
		_foes.append(e)


## Sind alle erschlagen? Kommt 4 s lang keiner heran (abgehängt, zwischen Bäumen fest, in die Tiefe gelaufen), tauchen sie nah wieder auf.
func _cleared() -> bool:
	_foes = _foes.filter(func(e): return is_instance_valid(e) and e.is_alive())
	for e in _foes:
		if Unmaking.lost_at(e.global_position) > 2.0:
			e.global_position = _spot(6.0)
			e.rise()
		if e.global_position.distance_to(_hero.global_position) < 9.0:
			_near_t = _t
	if _t > _near_t + 4.0:
		_near_t = _t
		for e in _foes:
			e.global_position = _spot(6.0)
			e.rise()
	if not _foes.is_empty():
		_last = _foes[0].global_position
	return _foes.is_empty()


## Stelle auf dem Grat, dist m vom Helden, im Dunkeln und mit Luft zwischen den Bäumen.
func _spot(dist: float) -> Vector3:
	var forest := get_tree().get_first_node_in_group("forest")
	var best := LanternRoad.at(_s() - dist)
	var room := -1.0
	for i in 16:
		var p := _hero.global_position + Vector3(0, 0, -dist).rotated(Vector3.UP, TAU * i / 16.0)
		if Unmaking.lost_at(p) > -2.0 or not Outland.is_outside(p, 3.0):
			continue
		var tree: int = forest.nearest(p, 3.0)
		var r: float = randf() + (3.0 if tree < 0 else forest.tree_pos(tree).distance_to(p)) - (4.0 if Lights.fixed_source_at(p) else 0.0)
		if r > room:
			room = r
			best = p
	return best


## Was von einem Erschlagenen tropft (LanternRoad.render).
func render(e: EnemyBase) -> void:
	if chapter < ORDER:
		return                     # noch hat es keiner gesehen
	EmberStream.release(_hero, e.global_position + Vector3(0, 0.6, 0), 0, Vector3.ZERO, _hero, true)
	if chapter == HARVEST:
		brim = minf(brim + 1.0 / (WAVES[0] + WAVES[1] + WAVES[2] - 12), 1.0)
		_hero.heal(_hero.max_hp() * 0.012)


# --- Rand der Welt ---------------------------------------------------------------------------------------------------

func _survey() -> void:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.03
	n.fractal_octaves = 3
	for z in SIZE.y:
		for x in SIZE.x:
			var p := FROM + Vector2(x, z) * CELL
			var q := LanternRoad.locate(Vector3(p.x, 0, p.y))
			var w := n.get_noise_2dv(p) * 7.0
			_along.append(q.x + w * 0.6)
			_beside.append(minf(minf(q.y - HALF + w, -20.0 - p.y), p.distance_to(Vector2(LanternRoad.HOLLOW.x, LanternRoad.HOLLOW.z)) - 15.0 + w * 0.5))


func _field(edge: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_along.size())
	for i in out.size():
		var m := maxf(_along[i] - edge, _beside[i])
		out[i] = clampf(m * (2.2 if m > 0.0 else 4.4), -60.0, 60.0)   # Risse nur nah am Rand, die Straße bleibt ganz
	return out


func _whole() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(_along.size())
	out.fill(-60.0)
	return out


func _lay(now: PackedFloat32Array, then: PackedFloat32Array) -> void:
	Unmaking.it.lay(FROM, CELL, SIZE, now, then)


func _sweep(a: float, b: float, s: float) -> void:
	var from := _t
	while _t - from < s:
		Unmaking.it._t = lerpf(a, b, smoothstep(0.0, 1.0, (_t - from) / s))
		await tick
	Unmaking.it._t = b


func _crack_step(delta: float) -> void:
	if _crack < 0.0:
		if _edge - maxf(_want, _s() + BACK) < 4.0:
			return
		_next = maxf(_want, _s() + BACK)
		_crack = 0.0
		_lay(_field(_edge), _field(_next))
		Sfx.play("collapse", 0.0, 0.08)
		get_tree().call_group("camera", "impact", 0.55)
		for i in 5:
			ImpactFx.dust(_main, LanternRoad.at(_next + 1.0 + i, randf_range(-6.0, 6.0)), Vector3.UP)
		return
	var was := _crack
	_crack += delta
	Unmaking.it._t = smoothstep(0.0, CRACK, _crack)
	if was < 0.5 and _crack >= 0.5:
		for i in LAMPS:
			if LanternRoad.STEP * (i + 1) > _next and LanternRoad.STEP * (i + 1) <= _edge + 2.0:
				lamps[i].drop()
				if _keepers.has(i):
					_keepers[i].set_process(true)
					_keepers[i].drop()
					_keepers.erase(i)
	if _crack >= CRACK:
		_crack = -1.0
		_edge = _next
		_lay(_field(_edge), _field(_edge))


# --- Ablauf ----------------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_folk_step(delta)
	_hero.lantern.fat = move_toward(_hero.lantern.fat, brim, delta * 0.5)
	if not _hero.is_alive():
		return
	_t += delta
	_dt = delta
	if brim > 0.0:
		_hero.ally_rally(brim * Config.tallow_might, 0.0, 0.0, 0.5)
	if _night.step == FirstNight.ROAD:
		_crack_step(delta)
	tick.emit()


## Neben dem Grat und weit voraus im Dunkeln ist für ihn kein Weg. Er watet hinein wie gegen Strömung: je weiter, desto
## schwerer, bis er steht, und es schiebt ihn sanft zurück. Kein Schwarzbild, kein Sprung (2.1.2027, Max: „wie ein Reset“).
func _physics_process(delta: float) -> void:
	if _night.step != FirstNight.ROAD or not _hero.is_alive():
		return
	_warn -= delta
	var at := _hero.global_position
	var s := _s()
	var off := Unmaking.lost_at(at) / 3.0
	var ahead := (_limit - s) / 7.0
	var push := Vector3.ZERO
	if off > 0.0:
		var out := Vector3(Unmaking.lost_at(at + Vector3(0.5, 0, 0)) - Unmaking.lost_at(at - Vector3(0.5, 0, 0)), 0,
				Unmaking.lost_at(at + Vector3(0, 0, 0.5)) - Unmaking.lost_at(at - Vector3(0, 0, 0.5)))
		if out.length() < 0.1:   # weit draußen ist das Feld flach
			out = (at - LanternRoad.at(s)) * Vector3(1, 0, 1)
		push -= out.normalized() * minf(off * off, 3.0)
	if ahead > 0.0:
		push += (LanternRoad.at(s + 1.0) - LanternRoad.at(s)).normalized() * minf(ahead * ahead, 3.0)
	if push == Vector3.ZERO:
		return
	_hero.move_and_collide(push * Config.player_speed * delta)
	_hero.global_position.y = 0.0
	if _warn <= 0.0 and maxf(off, ahead) > 0.35:
		_warn = 6.0
		Sfx.play("omen", -8.0)
		_say("There is no ground out there. Stay by the lamps." if off > ahead else "Not without us. Nobody comes back from there alone.")


func _say(text: String) -> void:
	if not walkers.is_empty() and is_instance_valid(walkers[0]):
		walkers[0].say(text)


## Hier stirbt er nicht: Er geht in die Knie, die Laterne flammt auf und treibt alles zurück, dann steht er am selben Fleck auf.
func catch_fall() -> void:
	Lights.cold_flash(_hero.global_position, 9.0, AshFx.BONE, 2.2)
	Sfx.play("bell", -5.0)
	for e: EnemyBase in get_tree().get_nodes_in_group("enemies"):
		var away := (e.global_position - _hero.global_position) * Vector3(1, 0, 1)
		if away.length() < 9.0:
			e.knockback(away.normalized() * 9.0)
			e.frighten(3.0)
	_say(["Up, Keeper. Up. We have only you.", "Not here. Not like the others. Get up."].pick_random())


## Die Glocke: Kriecher meiden Licht, also geht es aus, das fernste zuerst.
func go_dark() -> void:
	for l: RoadLamp in [lamps[4], lamps[3], lamps[2], lamps[1], lamps[0]]:
		l.lit = false
		Sfx.play_at("snuff", l.global_position, 0.0, 0.1)
		await get_tree().create_timer(0.35, false).timeout
		if lamps.is_empty():
			return


## Übersprungen oder vorbei: Die Welt ist wieder ganz, und was er gelernt hätte, bleibt ihm.
func leave() -> void:
	if Unmaking.it.laid():
		Unmaking.it._redraw()
	if is_instance_valid(_horde):
		_horde.queue_free()
	Moments.dawn = 0.0
	brim = 0.0
	_hero.lantern.fat = 0.0
	if not _hero.skill_bar.owns("bow"):
		_hero.skill_bar.add_skill("bow")
	for l in lamps:
		l.queue_free()
	lamps.clear()
	visible = false
	set_process(false)
