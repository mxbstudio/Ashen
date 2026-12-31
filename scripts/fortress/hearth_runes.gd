## Glutrunen am Dorffeuer (31.12., Max: „Baue auch welche für das Dorf mit ein“): Dieselben Runen sprechen hier einen zweiten
## Satz mit eigener Bedeutung (RuneData.DEFS „hearth“). Die Fassungen öffnen sich, sobald der Stab voll ist; die Runen
## erwachen nicht durch Tote, sondern durch Asche aus dem Lager (awaken). Seltene Auslöser wirken stark, häufige schwach
## („might“). Hilfe fürs Tor (WAR) wartet, bis dort gekämpft wird, höchstens Config.hearth_war mal je Nacht.
class_name HearthRunes
extends RuneSockets

const WAR := ["stein", "dorn", "docht", "wacht", "stille", "schwur"]
const PLACES := [2.7, 0.75, -1.05]   # Winkel der drei Symbole ums Feuer
const GATE := Vector3(0, 0, -9.4)     # innen vor dem Tor: hier endet die Glutlinie
const FRONT := Vector3(0, 0, -14.0)   # draußen davor: hier stehen die Angreifer
const DEAR := {"bretter": 2, "holzkohle": 2, "stoff": 3, "leder": 3, "eisenerz": 3, "heilkraeuter": 3, "eisen": 5}   # so viel mehr wert als Holz
const HEARD := 24.0                  # m: so nah sieht und hört der Held das Feuer sprechen

var open := false                 # Fassungen offen?
var flare := 0.0                  # s: das Feuer lodert, ohne Holz zu verbrauchen
var glow := false                 # bis zum Morgen: größerer Lichtkreis, halber Holzverbrauch
var blaze := 0.0                  # s: alle Fenster leuchten
var haunt := 0.0                  # Bone: so emsig schleppen die Erschlagenen bis zum Morgen (0 = sie ruhen)
var slain := 0                    # erschlagene Angreifer seit Einbruch der Nacht
var sated := 0.0                  # Maw: s, in denen niemand hungriger wird
var fog := 0.0                    # Hush: s, in denen Nebel vor dem Tor liegt …
var lurking := 0.0                # … und die Stärke, mit der der Satz zur nächsten Belagerung wiederkommt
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
var _haunt_t := 0.0
var _shades: Array = []           # aus dem Spielstand: Schatten an den Werkbänken [x, z, s, Kraft]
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
	add_to_group("hearth")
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
	_rouse(at, RuneData.DEFS[id]["might"])


## Bone: Ein Angreifer ist gefallen.
func slay() -> void:
	slain += 1
	if slain % 30 == 0:
		fire("knochen", fort.stockpile.global_position)


## The Covenant: Der Stab hat gesprochen.
func answer() -> void:
	if fort.is_fire_burning():
		_rouse(middle(), 0.7)


func _other() -> RuneSockets:
	return hero.runes


func _rouse(at: Vector3, might: float) -> void:
	might *= twins()
	match _boost():
		"nacht": might *= 2.0
		"knochen": might *= 1.0 + 0.1 * minf(slain * 0.1, 10.0)
		"schlund":
			if fort.food >= 20.0:
				fort.food -= 8.0
				might *= 2.0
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
	haunt = 0.0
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
		"kette":
			for b in _block(at).slice(1, 5):
				_later(0.5, func() -> void: _then(b.work_spot(), might * 0.4, 1.0))
		"stille": lurking = maxf(lurking, might * 0.7)
		"hort":
			var n: int = hero.runes.spare_ash(ceili(might))
			if n > 0:
				fort.add_good("asche", n)
		"schwur":
			if hero.is_alive():
				hero.combat._heal(10.0 * sqrt(might) * hero.vital())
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
	_call()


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
			if word() == "eternal" and _attacked():   # The Endless Pyre
				hero.builds.powers["pyre"].rain(sqrt(might))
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
			_aid(b, Config.day_length * 3.0 if word() == "shift" else 90.0 * sqrt(might) * long, 1.5 * sqrt(might))
		"morgen":
			to = at
			var hurt := fort.residents.filter(func(r): return r.is_alive() and (r.sick > 0.0 or r.hp < r.max_hp() * 0.9))
			hurt.sort_custom(func(a, b): return a.hp / a.max_hp() < b.hp / b.max_hp())
			for r in hurt if word() == "table" else hurt.slice(0, ceili(3.0 * once)):
				r.mend(0.6)
			if word() == "table":
				for r in fort.residents:
					r.mind.relax(8.0)
		"knochen":
			to = fort.stockpile.global_position
			haunt = maxf(haunt, once)
		"schlund":
			to = middle()
			sated = maxf(sated, 60.0 * might * long)
		"kette":
			var bench := func(b): return b.built and b.has_craft()
			var block: Array = _block(at).filter(bench) if word() == "roof" else []
			if block.size() < 2:
				block = _houses(at, bench).slice(0, 2)
			if block.size() < 2:
				return
			to = block[0].work_spot()
			for i in block.size():
				_aid(block[i], Config.day_length if word() == "roof" else 100.0 * sqrt(might) * long, sqrt(might))
				if i > 0 and _seen(to):
					RuneFx.bind(_world(), block[i - 1], block[i], 5.0, 5.2)
		"stille":
			var secs := 10.0 * sqrt(might) * long * (2.5 if word() == "lost" else 1.0)
			if _seen(GATE) and fog <= 0.0:
				RuneFx.veil(_world(), FRONT + Vector3(0, 0.9, 0), Vector3(6.5, 0.7, 4.0), secs, 70, 4.2)
			fog = maxf(fog, secs)
		"hort":
			var g := _scarcest()
			to = fort.stockpile.global_position
			fort.add_good(g, minf(ceilf(5.0 * once / float(DEAR.get(g, 1))), fort.transport.room_for(g)))
			if _seen(to):
				ImpactFx.ash(_world(), to + Vector3(0, 0.8, 0), 1.4)
		"schwur":
			for r in fort.residents:
				if r.state == Resident.State.DEFEND:
					r.ally_rally(0.7 * sqrt(might), 0.3, 0.0, 25.0 * sqrt(might) * long, "Oath")
	_show(id, to)


## Ein Paar Hände mehr an dieser Werkbank: `secs` s lang, so stark wie `power` Arbeiter
func _aid(b: Building, secs: float, power: float) -> void:
	b.shade = maxf(b.shade, secs)
	b.shade_power = maxf(b.shade_power, power) if b.shade > secs else power


## Der Häuserblock, der Wand an Wand mit dem Haus bei `at` steht, dieses zuerst
func _block(at: Vector3) -> Array:
	var all: Array = fort.construction.quarter.plots()
	all.sort_custom(func(a, b): return a[2].global_position.distance_squared_to(at) < b[2].global_position.distance_squared_to(at))
	var out := all.slice(0, 1)
	for a in out:   # wächst, während wir hindurchgehen
		for b in all:
			if b not in out and Quarter._joined(a[0], b[0]):
				out.append(b)
	return out.map(func(p): return p[2]).filter(func(b): return b.built)


## Was dem Dorf am meisten fehlt: die Zutat, auf die eine Werkstatt wartet, sonst der kleinste Vorrat.
func _scarcest() -> String:
	for b in fort.buildings:
		if b.built and not b.lacking.is_empty():
			return b.lacking[0]
	var known: Array = ["holz", "stein", "getreide"] + DEAR.keys().filter(func(g): return fort.seen_goods.has(g))
	known.sort_custom(func(a, b): return fort.amount(a) * DEAR.get(a, 1) < fort.amount(b) * DEAR.get(b, 1))
	return known[0]


## Bone: Die Erschlagenen tragen fort, was an den Häusern liegt.
func _haul(dt: float) -> void:
	_haunt_t -= dt
	if haunt <= 0.0 or _haunt_t > 0.0:
		return
	_haunt_t = 6.0
	var best: Building = null
	var good := ""
	var most := 0.99
	for b in fort.buildings:
		for g in b.output:
			var n := minf(b.output_free(g), fort.transport.room_for(g))
			if b.built and n > most:
				most = n
				best = b
				good = g
	if best == null:
		return
	var n := floorf(minf(most, ceilf(2.0 * haunt)))
	best.output[good] -= n
	best.update_label()
	fort.add_good(good, n)
	for at: Vector3 in [best.work_spot(), fort.stockpile.global_position + Vector3(1.2, 0, 1.0)]:
		if _seen(at):
			RuneFx.guard(hero, at, fort.stockpile.global_position)


## Hush: Im Nebel verlieren sie das Tor und taumeln zurück.
func _stray(dt: float) -> void:
	fog = maxf(fog - dt, 0.0)
	if fog <= 0.0:
		return
	for e in _near(8.0):
		if not e.is_in_group("boss") and randf() < 0.4 * dt:
			e.slow(3.0)
			e.knockback(Vector3(randf_range(-8.0, 8.0), 0, -randf_range(13.0, 21.0)))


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
	for s in _shades:
		var b: Building = _houses(Vector3(s[0], 0, s[1]), func(b): return b.has_craft()).front()
		if b:
			b.shade = s[2]
			b.shade_power = s[3]
	_shades = []
	_haul(dt)
	_stray(dt)
	sated = maxf(sated - dt, 0.0)
	flare = maxf(flare - dt, 0.0)
	blaze = maxf(blaze - dt, 0.0)
	_shell_t -= dt
	if _shell_t <= 0.0:
		gate.shell = 0.0
	for b in fort.buildings:
		if b.shade > 0.0 and _seen(b.work_spot()) and not b.workers.any(func(w): return is_instance_valid(w) and w.on_shift()):   # der Schatten flackert an der Werkbank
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
		hero.runes.fire("schwur")
	_gate_hp = gate.hp
	if fort.defense.bell_on and not _bell or siege.active and not _raid:
		if lurking > 0.0 and slots[1] != "":
			var might := lurking
			lurking = 0.0
			if slots[1] in WAR:
				waiting.append(might)
			else:
				_then(middle(), might, 1.0)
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
		Sfx.play("chime", vol, 0.0, pitch(slots[1]) * 0.5)
	elif not Lights.below:
		Sfx.play("toll", -20.0, 0.02)


# --- Spielstand -------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	return sockets_data().merged({"open": open, "flare": flare, "glow": glow, "waiting": waiting, "war": war_left,
			"spoke": spoke, "held": held, "haunt": haunt, "slain": slain, "sated": sated, "lurking": lurking,
			"shades": fort.buildings.filter(func(b): return b.shade > 0.0).map(func(b): return [b.position.x, b.position.z, b.shade, b.shade_power])})


func load_data(d: Dictionary) -> void:
	load_sockets(d)
	open = bool(d.get("open", false))
	flare = float(d.get("flare", 0.0))
	glow = bool(d.get("glow", false))
	waiting = d.get("waiting", []).map(func(v): return float(v))
	war_left = int(d.get("war", Config.hearth_war))
	spoke = int(d.get("spoke", 0))
	held = float(d.get("held", 0.0))
	haunt = float(d.get("haunt", 0.0))
	slain = int(d.get("slain", 0))
	sated = float(d.get("sated", 0.0))
	lurking = float(d.get("lurking", 0.0))
	_shades = d.get("shades", [])
