## Glutrunen am Dorffeuer (31.12., Max: „Baue auch welche für das Dorf mit ein“): Dieselben Runen sprechen hier einen zweiten
## Satz mit eigener Bedeutung (RuneData.DEFS „hearth“). Die Fassungen öffnen sich, sobald der Stab voll ist; die Runen
## erwachen nicht durch Tote, sondern durch Asche aus dem Lager (awaken). Seltene Auslöser wirken stark, häufige schwach
## („might“). Hilfe fürs Tor (WAR) wartet, bis dort gekämpft wird, höchstens Config.hearth_war mal je Nacht.
class_name HearthRunes
extends RuneSockets

const WAR := ["stein", "dorn", "docht", "wacht"]
const PLACES := [2.7, 0.75, -1.05]   # Winkel der drei Symbole ums Feuer
const GATE := Vector3(0, 0, -9.4)     # innen vor dem Tor: hier endet die Glutlinie
const FRONT := Vector3(0, 0, -14.0)   # draußen davor: hier stehen die Angreifer
const HEARD := 24.0                  # m: so nah sieht und hört der Held das Feuer sprechen

var open := false                 # Fassungen offen?
var flare := 0.0                  # s: das Feuer lodert, ohne Holz zu verbrauchen
var glow := false                 # bis zum Morgen: größerer Lichtkreis, halber Holzverbrauch
var blaze := 0.0                  # s: alle Fenster leuchten
var waiting: Array = []           # Stärken der Hilfe, die noch aufs Tor wartet
var war_left := 0                 # so oft hilft es heute Nacht noch
var spoke := 0                    # seit dem Morgen, für den Bericht …
var held := 0.0                   # … was der Basalt am Tor abfing

var _ready_at := 0.0
var _war_at := 0.0
var _vein_at := 0.0
var _guard_t := 0.0               # s: der gefallene Wächter steht noch auf dem Steg …
var _guard_dmg := 0.0
var _guard_next := 0.0
var _shell_t := 0.0               # s, bis der Basalt am Tor zerfällt
var _gate_hp := 0.0
var _bell := false
var _raid := false

@onready var fort: Fortress = get_parent()
@onready var hero: Node3D = get_node("../../Player")
@onready var gate: Node3D = get_node("../Gate")
@onready var siege: Node = get_node("../../Siege")


func _init() -> void:
	place = "hearth"
	symbol_size = 1.9
	war_left = Config.hearth_war


func _ready() -> void:
	bag = hero.runes.bag   # ein Beutel für Stab und Feuer
	gate.blocked.connect(func(n: float) -> void:
		held += n
		if gate.shell <= 0.0:
			_shatter())


func middle() -> Vector3:
	return Fortress.FIRE_POS


func _lay(g: MeshInstance3D, i: int, _nth: int, _n: int, sway: float) -> void:
	g.global_position = middle() + Vector3(cos(PLACES[i]), 0, sin(PLACES[i])) * (3.05 + sway) + Vector3(0, 0.07, 0)
	g.rotation.y = PI / 4.0   # aufrecht für die Spielkamera


# --- Asche ------------------------------------------------------------------------------------------

## Asche aus dem Lager verbrennen, bis die Runen wach sind oder keine mehr da ist.
func awaken() -> void:
	var n := mini(lacking(), int(fort.amount("asche")))
	if n > 0:
		fort.add_good("asche", -n)
		feed(n)


## Ember als Auslöser: der Hüter wirft Asche ins Feuer. "" = geht.
func ash_blocker() -> String:
	if not awake(0) or not awake(1):
		return "The runes sleep"
	if _t < _ready_at:
		return "The hearth still burns high (%d s)" % ceili(_ready_at - _t)
	return "" if fort.amount("asche") >= Config.hearth_ash else "Not enough ash"


func burn_ash() -> void:
	if ash_blocker() == "":
		fort.add_good("asche", -Config.hearth_ash)
		fire("glut", middle())


# --- WHEN -------------------------------------------------------------------------------------------

## Etwas ist im Dorf geschehen, bei `at`.
func fire(id: String, at: Vector3) -> void:
	if slots[0] != id or not awake(0) or not awake(1) or _t < _ready_at or not fort.is_fire_burning():
		return
	_ready_at = _t + RuneData.DEFS[id]["rest"]
	var might: float = RuneData.DEFS[id]["might"] * twins() * (2.0 if _boost() == "nacht" else 1.0)
	if slots[1] in WAR and not _attacked():
		if waiting.size() < 3:
			waiting.append(might)
			_heat[1] = 3.0
			_sound(-6.0)
		return
	_speak(at, might)


## Neuer Tag: Bericht der Nacht, dann der Auslöser „a new day breaks“.
func morning() -> void:
	if spoke > 0:
		fort.message.emit("Your hearth spoke %s.%s" % ["once" if spoke == 1 else "%d times" % spoke,
				" Its basalt took %d damage for the gate." % roundi(held) if held >= 1.0 else ""])
	spoke = 0
	held = 0.0
	glow = false
	war_left = Config.hearth_war
	fire("morgen", middle())


func _boost() -> String:
	return slots[2] if awake(2) else ""


func _attacked() -> bool:
	return siege.active and not _near(7.0).is_empty()


## Gegner im Umkreis r vor dem Tor, der nächste zuerst
func _near(r: float) -> Array:
	return hero.runes._near(FRONT, r)


# --- THEN und AND -----------------------------------------------------------------------------------

func _speak(at: Vector3, might: float) -> void:
	if slots[1] in WAR:
		if war_left <= 0:
			return
		war_left -= 1
		_war_at = _t + 6.0
	spoke += 1
	for i in 3:
		if awake(i):
			_heat[i] = 3.2 - 0.3 * i
	var long := 1.0
	match _boost():
		"stein": long = 2.0
		"glut": glow = true
		"flink":
			var houses := _houses(at, func(b): return b.built).slice(1, 3)
			for b in houses:
				_later(0.5, func() -> void: _then(b.work_spot(), might * 0.5, 1.0))
		"hall": _later(60.0, func() -> void: _then(at, might * 0.7, 1.0))
		"dorn":
			for i in 2:
				_later(2.0 + 2.0 * i, func() -> void: _thorns(might * 0.5))
		"docht": hero.combat._lantern(20.0 * minf(might, 1.0))
		"wacht":
			for r in fort.residents:
				if r.is_exposed() or r.state == Resident.State.DEFEND:
					r.ally_shield(25.0 * might, 12.0, 0.0)
		"nacht":
			for r in fort.residents:
				r.mind.fear(3.0)
		"morgen":
			for r in fort.residents:
				if r.global_position.distance_to(middle()) < 12.0:
					r.mind.relax(5.0 * might)
	_then(at, might, long)


## Die Wirkung. at = Ort des Auslösers, long = Vielfaches der Dauer (was keine Dauer hat, wird die Hälfte stärker).
func _then(at: Vector3, might: float, long: float) -> void:
	var id: String = slots[1]
	if id == "":
		return   # inzwischen herausgenommen (Echo, Swift)
	var once := might * (1.5 if long > 1.0 else 1.0)
	var to := GATE
	match id:
		"glut":
			to = middle()
			flare = maxf(flare, Config.day_length if word() == "eternal" else 60.0 * might * long)
		"flink":
			to = at
			for r in fort.residents:
				if r.global_position.distance_to(at) < 12.0:
					r.ally_rally(0.0, 0.5 * sqrt(might), 0.25, 40.0 * sqrt(might) * long, "swift")
		"stein":
			gate.shell = minf(gate.shell + gate.max_hp() * 0.12 * might, gate.max_hp() * 0.4)
			_shell_t = 45.0 * long
			if _seen(GATE):
				RuneFx.basalt(_world(), gate.global_position, 3.2)
		"hall":
			var b := _workshop(at, func(b): return b.workers.any(func(w): return is_instance_valid(w) and w.on_shift()))
			if b == null:
				b = _workshop(at, func(b): return not b.workers.is_empty())
			if b == null:
				return
			to = b.work_spot()
			b.hurry(maxf(once * 2.0, 1.0))
			if _seen(to):
				RuneFx.ripple(_world(), to, 3.0)
		"dorn": _thorns(once)
		"docht":
			blaze = 15.0 * long * sqrt(might)
			for e in _near(14.0):
				e.frighten(2.5 * long * sqrt(might))
				if e.is_in_group("boss"):
					continue
				e.knockback(Vector3(0, 0, -7.0))
			Lights.cold_flash(FRONT, 11.0, AshFx.BONE, 1.4)
		"wacht":
			_guard_t = maxf(_guard_t, 12.0 * long)
			_guard_dmg = hero.runes.avg * might
		"nacht":
			var b := _workshop(at, func(b): return b.shade <= 0.0 and not b.workers.any(func(w): return is_instance_valid(w) and w.on_shift()))
			if b == null:
				return
			to = b.work_spot()
			b.shade = 90.0 * sqrt(might) * long
			b.shade_power = 1.5 * sqrt(might)
		"morgen":
			to = at
			var hurt := fort.residents.filter(func(r): return r.is_alive() and (r.sick > 0.0 or r.hp < r.max_hp() * 0.9))
			hurt.sort_custom(func(a, b): return a.hp / a.max_hp() < b.hp / b.max_hp())
			for r in hurt.slice(0, ceili(3.0 * once)):
				r.mend(0.6)
	_show(id, to)


## Dornen brechen vor dem Tor aus dem Boden.
func _thorns(might: float) -> void:
	var foes := _near(5.0)
	if foes.is_empty():
		return
	if _seen(GATE):
		RuneFx.spikes(_world(), FRONT, 4.2)
	Sfx.play_at("slam", FRONT, -3.0, 0.1)
	for e in foes:
		e.take_damage(hero.runes.avg * 1.4 * might)
		if e.is_alive():
			e.stagger(0.6)


## Der Basalt am Tor bricht. Runenwort Basalt Crown: seine Splitter werfen die Angreifer zurück.
func _shatter() -> void:
	if word() != "crown":
		return
	RuneFx.ripple(_world(), FRONT, 8.0)
	RuneFx.spikes(_world(), FRONT, 4.0)
	Sfx.play_at("slam", FRONT, 0.0)
	for e in _near(7.0):
		e.stagger(1.5)
		e.knockback((e.global_position - gate.global_position).normalized() * 16.0 * Vector3(1, 0, 1))
		e.take_damage(hero.runes.avg)


## Gebäude, die `ok` erfüllen, das nächste zuerst
func _houses(at: Vector3, ok: Callable) -> Array:
	var out: Array = fort.buildings.filter(ok)
	out.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return out


## Nächste Werkstatt, die `ok` erfüllt und etwas zu tun hat (oder null)
func _workshop(at: Vector3, ok: Callable) -> Building:
	var list := _houses(at, func(b): return b.built and not b.resting and b.has_craft() and ok.call(b))
	return null if list.is_empty() else list[0]


func _later(t: float, what: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(what)


# --- Laufend ----------------------------------------------------------------------------------------

## So viel Holz braucht das Feuer (1 = wie immer).
func wood_use() -> float:
	return 0.0 if flare > 0.0 else 0.5 if glow else 1.0


func light() -> float:
	return 1.25 if flare > 0.0 or glow else 1.0


## Jede Sekunde aus fortress.advance (auch beim Zeitsprung)
func step(dt: float) -> void:
	flare = maxf(flare - dt, 0.0)
	blaze = maxf(blaze - dt, 0.0)
	_shell_t -= dt
	if _shell_t <= 0.0:
		gate.shell = 0.0
	for b in fort.buildings:
		if b.shade > 0.0 and _seen(b.work_spot()):   # der Schatten flackert an der Werkbank
			RuneFx.guard(hero, b.work_spot(), b.global_position, 0.0)
	if not open and not hero.runes.slots.has(""):
		open = true
		get_tree().call_group("hud", "toast", "Your staff is full. The hearth can speak too: set runes at the fire", 7.0)
	if not waiting.is_empty() and _t >= _war_at and _attacked():
		_speak(GATE, waiting.pop_front())


func _process(delta: float) -> void:
	_t += delta
	_draw_symbols(delta)
	if gate.hp < _gate_hp:
		fire("stein", GATE)
	_gate_hp = gate.hp
	if fort.defense.bell_on and not _bell or siege.active and not _raid:
		fire("hall", middle())
	_bell = fort.defense.bell_on
	_raid = siege.active
	if _guard_t > 0.0:
		_guard_t -= delta
		_guard_next -= delta
		if _guard_next <= 0.0:
			_guard_next = 0.7
			_strike()


## Der gefallene Wächter steht fahl auf dem Steg und wirft Glut auf den nächsten Angreifer.
func _strike() -> void:
	var post: Vector3 = fort.defense.nest_posts()[0][1] + Vector3(1.2, 0, 0)
	var foes := _near(10.0)
	if _seen(GATE):
		RuneFx.guard(hero, post, foes[0].global_position if not foes.is_empty() else post + Vector3.FORWARD)
		if not foes.is_empty():
			AshFx.beam(_world(), gate.global_position, foes[0].global_position, 1.0, false, 0.4)
	if not foes.is_empty():
		foes[0].take_damage(_guard_dmg)


# --- Bild -------------------------------------------------------------------------------------------

func _seen(at: Vector3) -> bool:
	return not Lights.below and hero.global_position.distance_to(at) < HEARD


## Das Feuer spricht: Siegel ums Feuer, eine Glutlinie läuft durch die Gassen zum Ort, dort glimmt das Zeichen auf.
func _show(id: String, to: Vector3) -> void:
	_sound(-3.0)
	if _t < _vein_at or not (_seen(middle()) or _seen(to)):
		return
	_vein_at = _t + 4.0
	RuneFx.seal(_world(), middle(), id, 3.0, 3.0, 1.3)
	var way := to - middle()
	if way.length() < 4.0:
		return
	var from := middle() + way.normalized() * 1.5
	var pts := PackedVector3Array([from])
	pts.append_array(fort.paths.route(from, to))
	pts.append(to)
	var secs := RuneFx.vein(_world(), pts)
	_later(secs, func() -> void: RuneFx.seal(_world(), to, id, 2.4 if to == GATE else 1.6, 2.4, 1.3))


## In der Ferne nur ein leiser Glockenton.
func _sound(vol: float) -> void:
	if _seen(middle()):
		Sfx.play("chime", vol, 0.0, 0.0, pitch(slots[1]) * 0.5)
	elif not Lights.below:
		Sfx.play("toll", -20.0, 0.02)


# --- Spielstand -------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	return sockets_data().merged({"open": open, "flare": flare, "glow": glow, "waiting": waiting, "war": war_left,
			"spoke": spoke, "held": held})


func load_data(d: Dictionary) -> void:
	load_sockets(d)
	open = bool(d.get("open", false))
	flare = float(d.get("flare", 0.0))
	glow = bool(d.get("glow", false))
	waiting = d.get("waiting", []).map(func(v): return float(v))
	war_left = int(d.get("war", Config.hearth_war))
	spoke = int(d.get("spoke", 0))
	held = float(d.get("held", 0.0))
