## Glutrunen des Helden (24.12.): Beutel, die drei Fassungen im Stab und der Satz, den sie sprechen (Texte: RuneData).
## Eine Rune ist kalt, wenn sie eingesetzt wird, und erwacht durch die Glut toter Gegner (feed). Der Satz spricht, sobald
## WHEN und THEN wach sind; AND kommt dazu, wenn es wacht. Schaden misst sich am mittleren Treffer des Helden (_avg).
class_name Runes
extends Node

const SaveGameScript := preload("res://scripts/save_game.gd")
const JUMPS := 1                  # so oft springt eine Kette (Thorn) höchstens weiter
const REACH := 8.0                # m, in denen ein Satz ohne eigenes Ziel einen Gegner sucht
const SHARD := 0.36               # m Größe der Steine am Stab
const ORBIT := 1.65               # m vom Helden kreisen ihre Symbole über den Boden
const CALM := 6.0                 # m: so nah gilt ein Gegner als Kampf
const SYMBOL := 1.05              # m Größe der Symbole
const NOTES := {"glut": 0, "flink": 3, "stein": 5, "hall": 7, "dorn": 10, "docht": 12, "wacht": 15, "nacht": -2, "morgen": 17}

var bag := {}                     # Rune -> Anzahl
var slots := ["", "", ""]
var embers := [0.0, 0.0, 0.0]     # gesammelte Glut je Fassung, wach ab Config.rune_wake
var found := 0
var kills := 0                    # seit dem letzten Fund (RuneDrops)
var last_day := 0                 # Tag des letzten Funds von einfachen Gegnern

var _avg := 12.0
var _strikes := 0
var _ready_at := 0.0              # Spielzeit, ab der der Satz wieder sprechen darf
var _whisper := 0.0
var _own := false                 # gerade tötet der Satz selbst: löst „an enemy dies“ nicht aus
var _t := 0.0
var _shards: Array[MeshInstance3D] = [null, null, null]
var _symbols: Array[MeshInstance3D] = [null, null, null]
var _glow := [0.0, 0.0, 0.0]      # Glut und Füllung der Symbole laufen den Steinen weich nach
var _full := [0.0, 0.0, 0.0]
var _calm := 1.0                  # im Kampf glimmen die Symbole schwächer, damit Angriffe am Boden lesbar bleiben
var _fight := false
var _mid := Vector3.INF           # Mitte des Kreises, folgt dem Helden weich
var _heat := [0.6, 0.6, 0.6]

@onready var hero: Node3D = get_parent()


func _ready() -> void:
	hero.dashed.connect(func() -> void: fire("flink"))


# --- Beutel und Fassungen ---------------------------------------------------------------------------

func add(id: String, n := 1) -> void:
	bag[id] = int(bag.get(id, 0)) + n


## Rune in Fassung i setzen ("" = nur herausnehmen). Sie ist danach kalt.
func put(i: int, id: String) -> void:
	if slots[i] == id or id != "" and int(bag.get(id, 0)) <= 0:
		return
	if slots[i] != "":
		add(slots[i])
	if id != "":
		bag[id] -= 1
		if bag[id] <= 0:
			bag.erase(id)
	slots[i] = id
	embers[i] = 0.0
	if _shards[i]:
		_shards[i].queue_free()
		_symbols[i].queue_free()
		_shards[i] = null


func awake(i: int) -> bool:
	return slots[i] != "" and embers[i] >= Config.rune_wake


## Glut toter Gegner: füllt die Fassungen der Reihe nach.
func feed(amount: float) -> void:
	for i in 3:
		if slots[i] == "" or awake(i):
			continue
		var take := minf(amount, Config.rune_wake - embers[i])
		embers[i] += take
		amount -= take
		_heat[i] = maxf(_heat[i], 1.0)
		if awake(i):
			_wake(i)
		if amount <= 0.0:
			return


func _wake(i: int) -> void:
	_heat[i] = 3.4
	Sfx.play("chime", 3.0, 0.0, 0.0, _pitch(slots[i]))
	ImpactFx.sparks(hero.get_parent(), _shards[i].global_position if _shards[i] else hero.global_position, 24)
	if word() != "":
		_reveal(word())
	elif awake(0) and awake(1):
		get_tree().call_group("hud", "toast", RuneData.sentence(_said()), 5.0)


## Steckt diese Rune wach im Stab?
func has(id: String) -> bool:
	return id in _said()


## Was wach ist, der Rest ""
func _said() -> Array:
	return range(3).map(func(i): return slots[i] if awake(i) else "")


func word() -> String:
	return RuneData.word_of(_said())


## Ein Runenwort erwacht: beim ersten Mal wandert es in den Kodex (Erbe).
func _reveal(w: String) -> void:
	var e: Dictionary = SaveGameScript.erbe()
	var known: Array = e.get("words", [])
	if not known.has(w):
		known.append(w)
		e["words"] = known
		SaveGameScript.erbe_write(e)
	RuneFx.seal(hero.get_parent(), hero.global_position, slots[1], 3.2, 3.0, 1.3)
	AshFx.wave(hero.get_parent(), hero.global_position, 4.5, 0.0, 0.4, 0.0, 1.3)
	Lights.cold_flash(hero.global_position, 7.0, AshFx.EMBER, 1.8)
	get_tree().call_group("camera", "impact", 0.8)
	get_tree().call_group("hud", "found", "Runeword", RuneData.WORDS[w]["name"], AshFx.EMBER)
	Sfx.play("toll", 3.0, 0.0)
	for i in 3:
		_heat[i] = 3.4


static func known_words() -> Array:
	return SaveGameScript.erbe().get("words", [])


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
	_avg = lerpf(_avg, amount, 0.08)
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
	var p: float = _avg * Config.rune_damage * (1.0 + 0.3 * (_said().size() - _kinds()))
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
	Sfx.play("chime", 0.0, 0.0, 0.0, _pitch(id) * pow(2.0, jump / 6.0))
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
				a.ally_shield(_avg * 0.8, 4.0, 0.0)
		"morgen": hero.combat._heal(4.0)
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
	Lights.cold_flash(at, 3.4 * size, AshFx.BONE if id in ["docht", "morgen", "wacht"] else AshFx.EMBER, 0.8)
	ImpactFx.sparks(world, at + Vector3(0, 0.6, 0), 18)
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
			AshFx.wave(world, at, r * 1.6, 0.0, 0.3, 0.0, 1.2)
			AshFx.wave(world, at, r * 1.1, 0.0, 0.3, 0.12, 0.8)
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


func _kinds() -> int:
	var k := {}
	for i in 3:
		k[slots[i] if awake(i) else str(i)] = true
	return k.size()


static func _pitch(id: String) -> float:
	return pow(2.0, NOTES[id] / 12.0)


# --- Bild: die Steine kreisen um den Kopf des Stabs, ihre Symbole über den Boden um den Helden ------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if slots[0] == "nacht" and hero.madness.stage() > 0:
		_whisper += delta
		if _whisper > 6.0 - hero.madness.stage():
			_whisper = 0.0
			fire("nacht")
	var staff: Node3D = hero.fig.staff if hero.fig else null
	var shown: bool = staff != null and staff.is_visible_in_tree()
	var stirs := RuneData.almost(slots) != ""
	var here := hero.global_position
	_mid = here if _mid.distance_to(here) > 3.0 else _mid.lerp(here, 1.0 - exp(-10.0 * delta))
	if Engine.get_process_frames() % 12 == 0:
		_fight = hero.combat.nearest_enemy(CALM) != null
	_calm = move_toward(_calm, 0.45 if _fight else 1.0, delta)
	var set_n := 3 - slots.count("")
	var nth := -1
	for i in 3:
		if slots[i] == "":
			continue
		if _shards[i] == null:
			_shards[i] = RuneFx.stone(slots[i], SHARD)
			_shards[i].top_level = true
			add_child(_shards[i])
			_symbols[i] = RuneFx.symbol(slots[i], SYMBOL)
			_symbols[i].top_level = true
			_glow[i] = 0.0   # blendet weich ein
			_full[i] = 0.0
			add_child(_symbols[i])
			_heat[i] = 0.6
		nth += 1
		var twin: bool = slots.count(slots[i]) > 1
		_heat[i] = lerpf(_heat[i], (1.9 if twin else 1.3) if awake(i) else 0.6, 1.0 - exp(-3.5 * delta))
		var s := _shards[i]
		var g := _symbols[i]
		var full: float = embers[i] / Config.rune_wake
		s.material_override.set_shader_parameter("fill", full)
		s.material_override.set_shader_parameter("heat", _heat[i])
		_full[i] = lerpf(_full[i], full, 1.0 - exp(-4.0 * delta))
		_glow[i] = lerpf(_glow[i], minf(_heat[i], 2.4) * (_calm if _heat[i] < 2.0 else 1.0), 1.0 - exp(-7.0 * delta))
		g.material_override.set_shader_parameter("fill", _full[i])
		g.material_override.set_shader_parameter("heat", _glow[i])
		var out := Vector3.RIGHT.rotated(Vector3.UP, -_t * 0.36 - TAU * nth / set_n) * (ORBIT + (0.07 * sin(_t * 5.0 + i * 2.1) if stirs else 0.0))   # schwankt: ein Runenwort ist nah
		g.visible = hero.is_alive()
		g.global_position = HexField.ground(Vector2(_mid.x + out.x, _mid.z + out.z)) + Vector3(0, 0.02, 0)
		g.scale = Vector3.ONE * (1.0 + 0.08 * maxf(_glow[i] - 1.3, 0.0))
		s.visible = shown
		if not shown:
			continue
		var up := staff.global_basis.y.normalized()
		var side := up.cross(Vector3.UP).normalized()
		var a := _t * 1.1 + TAU * i / 3.0
		var at: Vector3 = staff.global_transform * Vector3(0, 1.36, 0) + (side * cos(a) + side.cross(up) * sin(a)) * SHARD
		if stirs:
			at += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.035
		s.global_position = at if s.global_position.distance_to(at) > 4.0 else s.global_position.lerp(at, 1.0 - exp(-16.0 * delta))
		var eye := get_viewport().get_camera_3d().global_basis
		s.global_basis = eye.rotated(eye.y, 0.35 * sin(_t * 1.3 + i * 2.0)).rotated(eye.z, 0.16 * sin(_t * 1.7 + i)).scaled(
				Vector3.ONE * SHARD * (1.0 + 0.12 * maxf(_heat[i] - 2.0, 0.0)))


# --- Spielstand -------------------------------------------------------------------------------------

func save_data() -> Dictionary:
	return {"bag": bag, "slots": slots, "embers": embers, "found": found, "kills": kills, "day": last_day}


## old = Fassungen aus Spielständen vor dem 24.12.; dort war d selbst der Beutel. Ihre Runen kommen in den neuen Beutel.
func load_data(d: Dictionary, old: Dictionary) -> void:
	for i in 3:
		put(i, "")
	bag = {}
	var b: Dictionary = d.get("bag", d if not d.has("slots") else {})
	for id in b:
		if RuneData.DEFS.has(id):
			add(id, int(b[id]))
	for part in old.values():
		for e in part:
			if RuneData.DEFS.has(e["id"]):
				add(e["id"])
	var s: Array = d.get("slots", slots)
	for i in 3:
		if RuneData.DEFS.has(s[i]):
			add(s[i])
			put(i, s[i])
			embers[i] = float(d["embers"][i])
	found = int(d.get("found", 0))
	kills = int(d.get("kills", 0))
	last_day = int(d.get("day", 0))
