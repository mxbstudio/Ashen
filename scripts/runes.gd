## Glutrunen des Helden (24.12.): was der Satz im Stab auslöst und bewirkt (Texte: RuneData; Beutel, Fassungen und Erwachen
## durch die Glut toter Gegner: RuneSockets). Schaden misst sich am mittleren Treffer des Helden (avg).
class_name Runes
extends RuneSockets

const JUMPS := 1                  # so oft springt eine Kette (Thorn) höchstens weiter
const REACH := 8.0                # m, in denen ein Satz ohne eigenes Ziel einen Gegner sucht
const ORBIT := 1.70               # m vom Helden kreisen ihre Symbole über den Boden
const CALM := 6.0                 # m: so nah gilt ein Gegner als Kampf

var found := 0
var kills := 0                    # seit dem letzten Fund (RuneDrops)
var last_day := 0                 # Tag des letzten Funds von einem Runenträger

var avg := 12.0
var _strikes := 0
var _ready_at := 0.0              # Spielzeit, ab der der Satz wieder sprechen darf
var _whisper := 0.0
var _own := false                 # gerade tötet der Satz selbst: löst „an enemy dies“ nicht aus
var _fight := false
var _mid := Vector3.INF           # Mitte des Kreises, folgt dem Helden weich

@onready var hero: Node3D = get_parent()


func _ready() -> void:
	hero.dashed.connect(func() -> void: fire("flink"))


# --- WHEN -------------------------------------------------------------------------------------------

## Etwas ist geschehen. foe = Gegner, bei dem der Satz wirkt (sonst der nächste).
func fire(id: String, foe: Node3D = null) -> void:
	if slots[0] != id or not awake(0) or not awake(1) or _t < _ready_at or not hero.is_alive():
		return
	if not is_instance_valid(foe):
		foe = hero.combat.nearest_enemy(REACH)
	if foe == null:
		return
	_ready_at = _t + RuneData.DEFS[id]["cd"]
	_speak(foe.global_position)


## Ein Angriff des Helden hat getroffen (combat.hit).
func struck(foe: Node3D, amount: float, ctx: Dictionary) -> void:
	avg = lerpf(avg, amount, 0.08)
	if not ctx.has("rune"):   # je Angriff nur einmal zählen, egal wie viele er trifft
		ctx["rune"] = true
		_strikes += 1
		if _strikes % 4 == 0:
			fire("hall", foe)
		if ctx.get("combo", false):
			fire("morgen", foe)
	if foe.is_alive() and foe.hp < foe.max_hp * 0.5:
		fire("dorn", foe)


func on_kill(foe: Node3D) -> void:
	kills += 1
	if not _own:
		fire("glut", foe)


# --- THEN und AND -----------------------------------------------------------------------------------

func _speak(at: Vector3, jump := 0) -> void:
	var id: String = slots[1]
	var w := word()
	var boost: String = slots[2] if awake(2) else ""
	var size := 1.0
	var p: float = avg * Config.rune_damage * twins()
	if w != "":
		size = 1.8 if w == "grave" else 1.25
		if w != "pyre":   # spricht bei jedem Tod, das ist stark genug
			p *= 1.5
	p *= pow(0.9, jump)
	if boost == "nacht":
		p *= 2.0
		hero.madness.add(2.0)
	for i in 3:
		if awake(i):
			_heat[i] = 3.2 - 0.3 * i
	Sfx.play("chime", 0.0, 0.0, 0.0, pitch(id) * pow(2.0, jump / 6.0))
	var fallen := _then(id, at, p, size)
	match boost:
		"flink":
			var next := _near(at, 9.0).filter(func(e): return e.global_position.distance_to(at) > 1.0).slice(0, 2)
			for e in next:
				_later(0.15, func() -> void:
					if is_instance_valid(e):
						_then(id, e.global_position, p * 0.6, size * 0.8))
		"hall": _later(0.45, func() -> void: _then(id, at, p * 0.7, size * 1.15))
		"glut": _burning(at, p * 0.2, 2.2 * size)
		"stein":
			for e in _near(at, 2.6 * size):
				e.root(3.0 if w == "grave" else 1.5)
		"dorn":
			if not fallen.is_empty() and jump < JUMPS:
				_later(0.28, func() -> void: _speak(fallen[0], jump + 1))
		"docht": hero.combat._lantern(6.0 if w == "candle" else 2.0)
		"wacht":
			for a in hero.combat.allies(8.0, true):
				a.ally_shield(avg * 0.8, 4.0, 0.0)
		"morgen": hero.combat._heal(4.0 * hero.vital())
	if w == "candle":
		hero.madness.add(-3.0)
	elif w == "steps" and not fallen.is_empty():
		hero._dash_cd = 0.0


## Die Wirkung bei `at`. Gibt die Orte der Gefallenen zurück.
func _then(id: String, at: Vector3, p: float, size: float) -> Array:
	var world := hero.get_parent()
	var w := word()
	var r := 2.6 * size
	RuneFx.seal(world, at, id, 1.75 * size, 1.7)
	Lights.cold_flash(at, 3.4 * size, AshFx.EMBER, 0.45)
	ImpactFx.sparks(world, at + Vector3(0, 0.3, 0), 7)
	get_tree().call_group("camera", "impact", 0.25)
	match id:
		"glut":
			RuneFx.fire(world, at, r)
			Sfx.play_at("slam", at, -6.0, 0.1)
			return _hurt(_near(at, r), p, func(e): e.ignite(p * 0.15, 3.0))
		"flink":
			var foes := _near(at, 7.0).slice(0, 5)
			for e in foes:
				AshFx.beam(world, hero.global_position, e.global_position, 0.0, false, 0.4)
			Sfx.play_at("shoot", at, -2.0, 0.1)
			return _hurt(foes, p * 0.7)
		"stein":
			RuneFx.spikes(world, at, r)
			Sfx.play_at("slam", at, -3.0, 0.1)
			return _hurt(_near(at, r), p * 1.2)
		"hall":
			RuneFx.ripple(world, at, r * 1.6)
			RuneFx.ripple(world, at, r * 1.1, 0.16, 1.1)
			Sfx.play("toll", -8.0, 0.03)
			return _hurt(_near(at, r * 1.6), p * 0.7, func(e): e.stagger(0.5))
		"dorn":
			var foes := _near(at, r * 1.15)
			for e in foes:
				RuneFx.cut(world, e)
				_bleed(e, p * 0.3)
			return _hurt(foes, p * 0.3)
		"docht":
			RuneFx.pillar(world, at, 0.7 * size)
			Sfx.play_at("slam", at, -5.0, 0.1)
			return _hurt(_near(at, r * 0.75), p * 1.8)
		"wacht":
			for i in 3 if w == "fallen" else 1:
				_guard(at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0) * (1.3 if w == "fallen" else 0.0), p * 0.6, r)
		"nacht":
			var foes := _near(at, r * (1.5 if w == "steps" else 1.0)).slice(0, 5 if w == "steps" else 1)
			for e in foes:
				RuneFx.shadow(hero, e)
				if w == "king" and e.hp < e.max_hp * 0.35 and not e.is_in_group("boss"):
					e.hp = minf(e.hp, 1.0)
			Sfx.play_at("swing", at, 0.0, 0.1)
			return _hurt(foes, p * (1.2 if w == "steps" else 2.0))
		"morgen":
			RuneFx.sunburst(world, at, r * 1.25)
			Sfx.play_at("slam", at, -8.0, 0.1)
			return _hurt(_near(at, r * 1.25), p * 0.5, func(e): e.stagger(1.4))
	return []


func _hurt(foes: Array, p: float, then := Callable()) -> Array:
	var fallen := []
	for e in foes:
		var at: Vector3 = e.global_position
		_own = true
		e.take_damage(p, hero)
		_own = false
		if not e.is_alive():
			fallen.append(at)
		elif then.is_valid():
			then.call(e)
	return fallen


## Lebende Gegner um `at`, der nächste zuerst
func _near(at: Vector3, r: float) -> Array:
	var out: Array = hero.combat.enemies().filter(func(e): return not e.is_converted() and hero.combat._flat_dist(e.global_position, at) <= r + e.hit_radius)
	out.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return out


func _later(t: float, what: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(func() -> void:
		if hero.is_alive():
			what.call())


func _bleed(e: Node3D, p: float) -> void:
	for i in 4:
		await get_tree().create_timer(0.7, false).timeout
		if not is_instance_valid(e) or not e.is_alive():
			return
		_hurt([e], p)
		Blood.hit(hero.get_parent(), e.global_position + Vector3(0, 0.8, 0), Vector3.ZERO, 0.5)


func _burning(at: Vector3, dps: float, r: float) -> void:
	for i in 6:
		await get_tree().create_timer(0.5, false).timeout
		RuneFx.fire(hero.get_parent(), at, r * 0.8, 3)
		for e in _near(at, r):
			e.ignite(dps, 1.0)


## Aus dem Siegel steht ein gefallener Wächter auf und schlägt dreimal zu.
func _guard(at: Vector3, p: float, r: float) -> void:
	at += (hero.global_position - at).limit_length(1.4)   # vor dem Gegner, nicht in ihm
	for i in 3:
		var foes := _near(at, r + 1.5).slice(0, 3)
		RuneFx.guard(hero, at, foes[0].global_position if not foes.is_empty() else at + Vector3.BACK)
		for e in foes:
			RuneFx.cut(hero.get_parent(), e)
		Sfx.play_at("swing", at, -3.0, 0.1)
		_hurt(foes, p)
		await get_tree().create_timer(0.55, false).timeout


# --- Bild: die Symbole ziehen durch den Boden um den Helden -----------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if slots[0] == "nacht" and hero.madness.stage() > 0:
		_whisper += delta
		if _whisper > 6.0 - hero.madness.stage():
			_whisper = 0.0
			fire("nacht")
	var here := hero.global_position
	_mid = here if _mid.distance_to(here) > 3.0 else _mid.lerp(here, 1.0 - exp(-10.0 * delta))
	if Engine.get_process_frames() % 12 == 0:
		_fight = hero.combat.nearest_enemy(CALM) != null
	_calm = move_toward(_calm, 0.6 if _fight else 1.0, delta)
	_draw_symbols(delta)


func middle() -> Vector3:
	return hero.global_position


## Dreht sich mit dem Kreis, Kopf zum Helden.
func _lay(g: MeshInstance3D, _i: int, nth: int, n: int, sway: float) -> void:
	var a := _t * 0.36 + TAU * nth / n
	var out := Vector3(cos(a), 0, sin(a)) * (ORBIT + sway)
	g.visible = hero.is_alive()
	g.global_position = Vector3(_mid.x + out.x, 0.07, _mid.z + out.z)
	g.rotation.y = atan2(out.x, out.z)


# --- Spielstand -------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	return sockets_data().merged({"bag": bag, "found": found, "kills": kills, "day": last_day})


## old = Fassungen aus Spielständen vor dem 24.12.; dort war d selbst der Beutel. Ihre Runen kommen in den neuen Beutel.
func load_data(d: Dictionary, old: Dictionary) -> void:
	bag.clear()   # derselbe Beutel gehört auch dem Dorffeuer
	var b: Dictionary = d.get("bag", d if not d.has("slots") else {})
	for id in b:
		if RuneData.DEFS.has(id):
			add(id, int(b[id]))
	for part in old.values():
		for e in part:
			if RuneData.DEFS.has(e["id"]):
				add(e["id"])
	load_sockets(d)
	found = int(d.get("found", 0))
	kills = int(d.get("kills", 0))
	last_day = int(d.get("day", 0))
