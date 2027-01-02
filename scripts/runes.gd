## Glutrunen des Helden (24.12.): was der Satz im Stab auslöst und bewirkt (Texte: RuneData; Beutel, Fassungen und Erwachen
## durch die Glut toter Gegner: RuneSockets). Schaden misst sich am mittleren Treffer des Helden (avg).
class_name Runes
extends RuneSockets

const JUMPS := 1                  # so oft springt eine Kette (Thorn) höchstens weiter
const REACH := 8.0                # m, in denen ein Satz ohne eigenes Ziel einen Gegner sucht
const ORBIT := 1.70               # m vom Helden kreisen ihre Symbole über den Boden
const DEAD_FOR := 25.0            # s: so lange liegt die Asche eines Gefallenen für Bone bereit
const CALM := 6.0                 # m: so nah gilt ein Gegner als Kampf

var pool: Array = RuneData.roll()   # die zehn Runen, die es in diesem Lauf gibt
var hidden := 0.0                 # s: Hush verbirgt ihn, nur Bosse sehen ihn noch (EnemyBase.player_available)
var found := 0
var kills := 0                    # seit dem letzten Fund (RuneDrops)
var last_day := 0                 # Tag des letzten Funds von einem Runenträger

var avg := 12.0
var _strikes := 0
var _ready_at := 0.0              # Spielzeit, ab der der Satz wieder sprechen darf
var _whisper := 0.0
var _own := false                 # gerade tötet der Satz selbst: löst „an enemy dies“ nicht aus
var _fight := false
var _dead: Array = []             # Bone: Asche der Gefallenen, die jüngste zuletzt: [Ort, Zeit, glimmendes Zeichen]
var _bound: Array = []            # Chain: Gefesselte [Gegner, Leben zuletzt, Schmerz der anderen, der noch aussteht] …
var _bound_t := 0.0               # … noch so viele s
var _ambush := 1.0                # Hush: so viel härter trifft der nächste Schlag aus dem Verborgenen
var _traps: Array = []            # Hush: [Ort, Schaden, Größe, scharf ab, Ende, Zeichen]
var _still := 0.0                 # Hush: s, die er schon steht
var _kept := 0                    # Hoard: Funde, die noch auf einen Gegner warten
var _ash_day := 0                 # Hoard: Asche aus Runen heute (Config.rune_ash_day)
var _ash_n := 0
var _mid := Vector3.INF           # Mitte des Kreises, folgt dem Helden weich

@onready var hero: Node3D = get_parent()


func _ready() -> void:
	hero.dashed.connect(func() -> void: fire("flink"))


# --- WHEN -------------------------------------------------------------------------------------------

## Etwas ist geschehen. foe = Gegner, bei dem der Satz wirkt (sonst der nächste). true = er hat gesprochen.
func fire(id: String, foe: Node3D = null) -> bool:
	if slots[0] != id or not awake(0) or not awake(1) or _t < _ready_at or not hero.is_alive():
		return false
	if not is_instance_valid(foe):
		foe = hero.combat.nearest_enemy(REACH)
	if foe == null and id == "schwur":
		foe = _at_gate()
	if foe == null:
		return false
	_ready_at = _t + RuneData.DEFS[id]["cd"]
	_speak(foe.global_position)
	return true


## Hoard: Beim Sammeln ist selten ein Gegner nah. Darum warten bis zu drei Funde auf den nächsten.
func gathered() -> void:
	if slots[0] == "hort" and not fire("hort"):
		_kept = mini(_kept + 1, 3)


func _other() -> RuneSockets:
	return get_tree().get_first_node_in_group("fortress").hearth


func answer() -> void:
	var foe: Node3D = hero.combat.nearest_enemy(REACH)
	foe = foe if foe else _at_gate()
	if foe and hero.is_alive():
		_speak(foe.global_position)


## Der vorderste Gegner vor dem Tor (oder null)
func _at_gate() -> Node3D:
	var foes := _near(HearthRunes.FRONT, 8.0)
	return null if foes.is_empty() else foes[0]


## Hush: Schlägt er aus dem Verborgenen zu, trifft dieser ganze Angriff härter (combat.hit).
func ambush(ctx: Dictionary) -> float:
	if hidden > 0.0:
		hidden = 0.0
		ctx["ambush"] = _ambush
		RuneFx.ripple(hero.get_parent(), hero.global_position, 3.0)
	return ctx.get("ambush", 1.0)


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
	if foe.hp + amount >= foe.max_hp - 0.1:
		fire("kette", foe)
	if foe.is_alive() and foe.hp < foe.max_hp * 0.5:
		fire("dorn", foe)
	elif not foe.is_alive() and ctx.has("ambush"):
		_fell([foe.global_position], 0)


func on_kill(foe: Node3D) -> void:
	kills += 1
	if has("knochen"):   # nur dann glimmt ihre Asche
		var mark := RuneFx.symbol("knochen", 0.85)
		mark.top_level = true
		add_child(mark)
		mark.global_position = Vector3(foe.global_position.x, 0.07, foe.global_position.z)
		mark.rotation.y = PI / 4.0
		mark.material_override.set_shader_parameter("heat", 0.0)
		_dead.append([foe.global_position, _t, mark])
		if _dead.size() > 10:
			_dead.pop_front()[2].queue_free()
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
	if boost == "schlund":
		var crowd := mini(_near(at, 4.0).size(), 8)
		p *= 1.0 + 0.12 * crowd
		size *= 1.0 + 0.04 * crowd
	if boost == "nacht":
		p *= 2.0
		hero.madness.add(2.0)
	for i in 3:
		if awake(i):
			_heat[i] = 3.2 - 0.3 * i
	Sfx.play("chime", 0.0, 0.0, pitch(id) * pow(2.0, jump / 6.0))
	var graves := _dead.slice(-3).map(func(d): return d[0]) if boost == "knochen" else []
	var fallen := _then(id, at, p, size, jump)
	match boost:
		"flink":
			var next := _near(at, 9.0).filter(func(e): return e.global_position.distance_to(at) > 1.0).slice(0, 2)
			for e in next:
				_later(0.15, func() -> void:
					if is_instance_valid(e):
						_then(id, e.global_position, p * 0.6, size * 0.8))
		"knochen":
			for g in graves:
				_later(0.2, func() -> void: _then(id, g, p * 0.6, size * 0.8))
		"kette":
			for e in _near(at, 9.0).filter(func(e): return e.hp < e.max_hp and e.global_position.distance_to(at) > 1.0).slice(0, 8):
				RuneFx.cut(hero.get_parent(), e)
				_hurt([e], p * 0.5)
		"stille": _set_trap(at, p * 0.9, size)
		"schwur":
			var foe := _at_gate()
			if foe and foe.global_position.distance_to(at) > 5.0:
				_then(id, foe.global_position, p * 0.8, size)
		"hall": _later(0.45, func() -> void: _then(id, at, p * 0.7, size * 1.15))
		"glut": _burning(at, p * 0.2, 2.2 * size)
		"stein":
			for e in _near(at, 2.6 * size):
				e.root(3.0 if w == "grave" else 1.5)
		"docht": hero.combat._lantern(6.0 if w == "candle" else 2.0)
		"wacht":
			for a in hero.combat.allies(8.0, true):
				a.ally_shield(avg * 0.8, 4.0, 0.0)
		"morgen": hero.combat._heal(4.0 * hero.vital())
	if w == "candle":
		hero.madness.add(-3.0)
	elif w == "steps" and not fallen.is_empty():
		hero._dash_cd = 0.0
	elif w == "breath":
		_hide(p)
	elif w == "fires":
		fallen.append_array(_then(id, hero.global_position, p * 0.8, size))
	_fell(fallen, jump)
	if jump == 0:
		_call()


## Was der Satz tötete: Thorn spricht ihn dort noch einmal, Hoard lässt Asche zurück.
func _fell(places: Array, jump: int) -> void:
	if places.is_empty() or not awake(2):
		return
	if slots[2] == "dorn" and jump < JUMPS:
		_later(0.28, func() -> void: _speak(places[0], jump + 1))
	elif slots[2] == "hort":
		for at in places:
			if spare_ash(1) > 0:
				LootDrop.drop(hero.get_parent(), at, AshFx.EMBER, Goods.name_of("asche"), "asche", func() -> String:
					hero.goods["asche"] = hero.goods.get("asche", 0) + 1
					return "+1 " + Goods.name_of("asche"))


## Asche aus Runen (Hoard, Stab und Dorffeuer zusammen): von n so viel, wie heute noch erlaubt ist.
func spare_ash(n: int) -> int:
	var day: int = get_tree().get_first_node_in_group("fortress").day
	if day != _ash_day:
		_ash_day = day
		_ash_n = 0
	n = mini(n, Config.rune_ash_day - _ash_n)
	_ash_n += n
	return n


## Die Wirkung bei `at`. Gibt die Orte der Gefallenen zurück; was erst später trifft, meldet sie selbst (_fell).
func _then(id: String, at: Vector3, p: float, size: float, jump := JUMPS) -> Array:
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
			if w == "choir":   # sie schlägt in jedem Gefesselten
				var hit := _bind(at, 7.0, 0.0)
				for b in _bound.duplicate():
					var here: Vector3 = b[0].global_position
					RuneFx.ripple(world, here, r)
					hit.append_array(_hurt(_near(here, r), p * 0.45, func(e): e.stagger(0.5)))
				Sfx.play("toll", -4.0, 0.03)
				return hit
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
			var many := w in ["steps", "breath"]
			var foes := _near(at, r * (1.5 if many else 1.0)).slice(0, 5 if many else 1)
			for e in foes:
				RuneFx.shadow(hero, e)
				if w == "king" and e.hp < e.max_hp * 0.35 and not e.is_in_group("boss"):
					e.hp = minf(e.hp, 1.0)
			Sfx.play_at("swing", at, 0.0, 0.1)
			return _hurt(foes, p * (1.2 if many else 2.0))
		"morgen":
			RuneFx.sunburst(world, at, r * 1.25)
			Sfx.play_at("slam", at, -8.0, 0.1)
			return _hurt(_near(at, r * 1.25), p * 0.5, func(e): e.stagger(1.4))
		"knochen":
			return _burst(at, p, size, w == "open")
		"schlund":
			var fallen := _hurt(_near(at, r * 2.0), p * 0.4)
			_pull(at, r * 2.0, r)
			return fallen
		"kette":
			return _bind(at, 7.0 * size, p * 0.5)
		"stille": _hide(p)
		"hort":
			var foes := _near(at, 9.0)
			foes.sort_custom(func(a, b): return a.hp < b.hp)
			for e in foes.slice(0, 4):
				EmberStream.release(hero, hero.global_position + Vector3(0, 1.3, 0), 1, Vector3.ZERO, e)
				_later(0.85, func() -> void:
					if is_instance_valid(e) and e.is_alive():
						ImpactFx.sparks(world, e._chest(), 8)
						_fell(_hurt([e], p * 0.8), jump))
		"schwur":
			RuneFx.arrows(world, at, r)
			Sfx.play_at("shoot", at, 0.0, 0.1)
			_later(0.45, func() -> void:
				Sfx.play_at("slam", at, -6.0, 0.1)
				_fell(_hurt(_near(at, r * 1.2), p * 0.9, func(e): e.ignite(p * 0.1, 3.0)), jump))
	return []


## Chain: Ketten zwischen den fünf nächsten Gegnern, 6 s lang (_share).
func _bind(at: Vector3, r: float, p: float) -> Array:
	var foes := _near(at, r).slice(0, 5)
	var fallen := _hurt(foes, p, func(e): e.root(0.8)) if p > 0.0 else []
	_bound = foes.filter(func(e): return e.is_alive()).map(func(e): return [e, e.hp, 0.0])
	_bound_t = 6.0
	for i in range(1, _bound.size()):
		RuneFx.bind(hero.get_parent(), _bound[i - 1][0], _bound[i][0], _bound_t)
	Sfx.play_at("gate", at, -4.0, 0.1)
	return fallen


## Bone: Die Asche der Gefallenen im Umkreis zerspringt (Open Grave: alle auf einem Haufen). Liegt keine da, birst der Boden schwächer.
func _burst(at: Vector3, p: float, size: float, heap: bool) -> Array:
	var world := hero.get_parent()
	var spots := []
	for d in _dead.filter(func(d): return d[0].distance_to(at) < 9.0).slice(-5):
		spots.append(d[0])
		_forget(d)
	if heap:
		_pull(at, 6.0 * size, 2.6)
		p *= 1.0 + 0.35 * spots.size()
	if heap or spots.is_empty():
		spots = [at]
		p *= 1.0 if heap else 0.7
	var fallen := []
	for s in spots:
		RuneFx.burst(world, s, 2.3 * size)
		Sfx.play_at("slam", s, -7.0, 0.15)
		fallen.append_array(_hurt(_near(s, 2.3 * size), p))
	return fallen


func _forget(d: Array) -> void:
	_dead.erase(d)
	d[2].queue_free()


## Maw: Zähne schließen sich, alles im Umkreis r rutscht auf einen Haufen (Bosse nicht).
func _pull(at: Vector3, r: float, teeth: float) -> void:
	RuneFx.maw(hero.get_parent(), at, r, teeth)
	Sfx.play_at("slam", at, -3.0, 0.1)
	for e in _near(at, r):
		if not e.is_in_group("boss"):
			var way: Vector3 = (at - e.global_position) * Vector3(1, 0, 1)
			e._knock = way.normalized() * sqrt(50.0 * maxf(way.length() - 0.7, 0.0))   # klingt mit 25 m/s² ab und endet am Haufen
			e.stagger(0.7)


## Hush: Asche verhüllt den Helden. p = Schaden des Satzes, er stärkt den nächsten Schlag.
func _hide(p: float) -> void:
	if hidden <= 0.0:
		RuneFx.veil(hero, Vector3(0, 0.9, 0), Vector3(0.45, 0.8, 0.45), 3.0, 26, 1.1)
	hidden = 3.0
	_ambush = 1.0 + minf(p / (avg * Config.rune_damage), 4.0)
	Sfx.play("dust", 0.0, 0.1)


func _set_trap(at: Vector3, p: float, size: float) -> void:
	var mark := RuneFx.symbol(slots[1], 1.3)
	mark.top_level = true
	add_child(mark)
	mark.global_position = Vector3(at.x, 0.07, at.z)
	mark.rotation.y = PI / 4.0
	_traps.append([at, p, size, _t + 1.3, _t + 14.0, mark])
	if _traps.size() > 3:
		_traps.pop_front()[5].queue_free()


## Was von Bone, Chain, Hush und Hoard nachwirkt, und die Auslöser, die auf der Stelle warten
func _linger(delta: float) -> void:
	hidden = maxf(hidden - delta, 0.0)
	_still = 0.0 if hero.velocity.length() > 0.5 else _still + delta
	_share(delta)
	if Engine.get_process_frames() % 6 != 0:
		return
	for d in _dead.duplicate():
		var age: float = _t - d[1]
		d[2].material_override.set_shader_parameter("heat", 0.75 * minf(age * 1.5, 1.0) * clampf((DEAD_FOR - age) * 0.4, 0.0, 1.0))
		if age > DEAD_FOR or not has("knochen"):
			_forget(d)
		elif slots[0] == "knochen" and age > 0.8 and d[0].distance_to(hero.global_position) < 1.3 and fire("knochen"):
			if _dead.has(d):   # der Satz selbst kann sie schon verbraucht haben
				_forget(d)
			break
	for s in _traps.duplicate():
		s[5].material_override.set_shader_parameter("heat", 0.9 * clampf(s[4] - _t, 0.0, 1.0))
		if _t > s[4] or _t > s[3] and slots[1] != "" and not _near(s[0], 1.6).is_empty():
			_traps.erase(s)
			s[5].queue_free()
			if _t <= s[4]:
				_fell(_then(slots[1], s[0], s[1], s[2]), JUMPS)
	if _still >= 1.0 and fire("stille"):
		_still = -INF   # erst nach dem nächsten Schritt wieder
	if slots[0] == "schlund" and _near(hero.global_position, 3.2).size() >= 4:
		fire("schlund")
	if _kept > 0 and fire("hort"):
		_kept -= 1


## Chain: Was einer der Gefesselten verliert, spüren die anderen zu zwei Fünfteln.
func _share(delta: float) -> void:
	_bound_t -= delta
	if _bound.is_empty():
		return
	var pain := 0.0
	for b in _bound:
		var hp: float = b[0].hp if is_instance_valid(b[0]) and b[0].is_alive() else 0.0
		b[2] -= maxf(b[1] - hp, 0.0)   # der eigene Schmerz zählt für ihn nicht
		pain += maxf(b[1] - hp, 0.0)
		b[1] = hp
	_bound = _bound.filter(func(b): return b[1] > 0.0) if _bound_t > 0.0 else []
	for b in _bound:
		b[2] += pain
		if b[2] * 0.4 > avg * 0.2:   # Kleines sammelt sich, sonst regnet es Zahlen
			_fell(_hurt([b[0]], b[2] * 0.4), JUMPS)
			b[1] = b[0].hp
			b[2] = 0.0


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
	_linger(delta)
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
	return sockets_data().merged({"bag": bag, "pool": pool, "found": found, "kills": kills, "day": last_day})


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
	if d.has("pool"):
		pool = d["pool"].filter(func(id): return RuneData.DEFS.has(id))
	else:   # Lauf von vor dem 31.12.: was es damals gab, und die sechs neuen dazu
		pool = RuneData.ORDER.duplicate()
