## The Second Harvest: Erschlagene Gegner stehen auf und dienen.
## Wie viele: House of the Risen 2, Grave Dirt 2, The Gleaner 4, je gefallene Grenze 2, je Vertiefung 1. Einer alle paar
## Sekunden; wen der Held mit The Gleaner selbst erschlägt, sofort, und mit ihr mähen alle rundum. Am Morgen trägt jeder eine Last heim und zerfällt, mit Grave
## Dirt bleiben zwei bei Tag (Grenze gefallen: alle). Rüstung: Ein Auferstandener fängt den schweren Schlag. Ganzer Build: Der
## letzte Boss steht einmal für dich auf.
extends BuildPower

const RiserBoss := preload("res://scripts/enemies/boss.gd")
const STRAY := 18.0               # m: weiter weg versinken sie und steigen neben dem Helden wieder auf
const REAP := 2.4                 # m um ihr Ziel: so weit mähen sie mit The Gleaner

var _risen: Array = []
var _next := 0.0                  # s bis der nächste von selbst aufsteht
var _shield := 0.0                # s bis wieder einer einen Schlag fängt
var _wake := 0                    # aus dem Spielstand: so viele stehen gleich wieder auf
var _own: Node3D = null           # diesen erschlug gerade ein Schlag des Helden


func cap() -> int:
	var n := 2 * int(builds.house(id)) + 2 * int(builds.charm(id)) + 4 * int(builds.sword(id)) + builds.depth(id)
	for part in ["charm", "blade"]:
		n += 2 * int(builds.open(id, part) and (builds.charm(id) if part == "charm" else builds.sword(id)))
	return n


func risen() -> Array:
	_risen = _risen.filter(func(e): return is_instance_valid(e) and e.is_alive())
	return _risen


func on_kill(e: Node3D, _burning: bool) -> void:
	if e.is_in_group("boss"):
		if builds.whole(id) and e.get_script() == RiserBoss:
			_raise_boss.call_deferred(e.tier, e.mini, e.night, e.global_position)
	elif _next <= 0.0 and risen().size() < cap():
		_next = 4.0
		_raise.call_deferred(e.global_position)
		e.set_meta("raised", true)


func struck(e: Node3D) -> void:
	if not e.is_alive() and builds.sword(id) and not e.is_in_group("boss") and not e.has_meta("raised") and risen().size() < cap():
		_raise.call_deferred(e.global_position)


func _raise(at: Vector3) -> void:
	if risen().size() >= cap():
		return
	var strong: float = EnemyBase.power_on_day(builds.fort().day, 1.0) * (1.0 + get_tree().get_first_node_in_group("siege").dread * Config.dread_tough)
	var e: EnemyBase = get_tree().get_first_node_in_group("spawner").raise("", at, strong)
	_risen.append(e)


func _raise_boss(tier: int, mini: int, night: int, at: Vector3) -> void:
	if _risen.any(func(e): return is_instance_valid(e) and e.get_script() == RiserBoss):
		return
	var b: EnemyBase = RiserBoss.new()
	b.configure(maxi(tier, 1), mini, night)
	b.player = hero
	get_tree().get_first_node_in_group("spawner").add_child(b)
	b.global_position = at
	b.remove_from_group("boss")
	b.max_hp *= 0.35
	b.convert(INF, false)
	b.rise()
	RuneFx.ripple(world(), at, 6.0)
	Lights.cold_flash(at, 6.0, AshFx.EMBER, 1.6)
	Sfx.play("roar", -2.0, 0.0)
	get_tree().call_group("hud", "toast", "%s rises again, and he is yours until dawn." % b.boss_name, 5.0)
	_risen.append(b)


func _process(delta: float) -> void:
	_next -= delta
	_shield -= delta
	if not hero.is_alive():
		return
	if _wake > 0 and _next <= 0.0:
		_wake -= 1
		_next = 0.4
		_raise(_beside())
	if Engine.get_process_frames() % 30 == 0:
		for e in risen():
			e.reap = REAP if builds.sword(id) else 0.0
			if e.is_inside_tree() and e._convert_target == null and e.global_position.distance_to(hero.global_position) > STRAY:
				ImpactFx.ash(world(), e.global_position, 1.2)
				e.global_position = _beside()
				ImpactFx.ash(world(), e.global_position, 1.2)
				e.pose("rise")


func _beside() -> Vector3:
	return hero.global_position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * 1.8


## Schwerer Schlag gegen den Helden: Der nächste Auferstandene wirft sich dazwischen.
func guard(amount: float) -> float:
	if _shield > 0.0 or amount < hero.max_hp() * 0.15 or not builds.clad(id):
		return amount
	for e in risen():
		if e.get_script() != RiserBoss and e.global_position.distance_to(hero.global_position) < 8.0:
			_shield = 10.0
			AshFx.beam(world(), hero.global_position, e.global_position, 1.0, false, 0.5)
			ImpactFx.ash(world(), hero.global_position + Vector3(0, 1.0, 0), 1.4)
			e._convert_t = 0.001   # zerfällt im nächsten Bild
			_risen.erase(e)
			return 0.0
	return amount


## Der Morgen graut: Lasten heimtragen, wer bleiben darf, bleibt (die anderen zerfallen danach mit crumble).
func dawn() -> void:
	var list := risen().filter(func(e): return e.get_script() != RiserBoss)
	if list.is_empty() or not builds.charm(id):
		return
	var fort := builds.fort()
	var wood := 0
	for i in list.size():
		if i % 3 < 2:
			wood += 1
	fort.add_good("holz", wood * Config.risen_load)
	fort.add_good("stein", (list.size() - wood) * Config.risen_load)
	fort.message.emit("Your risen carried home %d wood%s." % [wood * Config.risen_load,
			" and %d stone" % ((list.size() - wood) * Config.risen_load) if wood < list.size() else ""])
	for i in list.size():
		if builds.open(id, "charm") or i < 2:
			list[i].set_meta("stays", true)
			list[i].ally_heal(INF)


func clear() -> void:
	_risen.clear()
	_wake = 0


func staying() -> int:
	return _wake + risen().filter(func(e): return e.get_script() != RiserBoss).size()


func wake(n: int) -> void:
	_wake = n
	_next = 2.0
