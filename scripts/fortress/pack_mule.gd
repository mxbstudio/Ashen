## Das Packtier (26.12., Max: „ein Esel, den man mit zum Rohstoffe sammeln nehmen kann“). Gekauft im Stall ab Stufe 2.
## Draußen folgt es dem Helden und nimmt ihm Holz, Essen und Stein ab. Ist er im Dorf, bringt es die Last selbst erst zu
## Baustellen, denen sie fehlt, dann ins Lager. Es ist blind, hört aber Gegner: Ohren und Kopf drehen sich hin, die Glocke
## schlägt an. Stirbt es, bleibt die Last bei ihm liegen, bis der Held sie holt. Bei Belagerung steht es im Dorf.
class_name PackMule
extends Node3D

const HpBar := preload("res://scripts/hp_bar.gd")
const WorldScript := preload("res://scripts/world.gd")
const KEYS := {"wood": "holz", "food": "nahrung", "stone": "stein"}

var fort: Fortress
var cargo := {"wood": 0, "food": 0, "stone": 0}
var hp := Config.mule_hp
var body := Maultier.new()
var _bar := Node3D.new()
var _path: Array = []
var _goal := Vector3.INF
var _heard := Vector3.INF
var _think_t := 0.0
var _quiet := 0.0                  # s, bis die Glocke wieder anschlagen darf
var _wait := 0.0                   # Lager voll: so lange nicht noch einmal versuchen
var _gone := 0.0                   # s, seit es tot und leer ist


func _ready() -> void:
	add_to_group("prey")
	add_child(body)
	Umriss.add(body, Umriss.FOLK)
	_bar.set_script(HpBar)
	add_child(_bar)
	_bar.setup(1.0)
	_bar.position.y = 2.2
	_show()


func total() -> int:
	return cargo["wood"] + cargo["food"] + cargo["stone"]


func room() -> int:
	return Config.mule_capacity - total() if is_alive() else 0


func is_alive() -> bool:
	return hp > 0.0


func is_exposed() -> bool:
	return global_position.z < -12.3


## Im Dorf steht es bei den Leuten im Schutz – Eindringlinge lassen es in Ruhe.
func is_sheltered() -> bool:
	return not is_exposed()


## Nimmt es dem Helden gerade die Trage ab? (Dann sammelt er einfach weiter.)
func serves(hero: Node3D) -> bool:
	return room() > 0 and is_exposed() and _far(hero.global_position) < 9.0


func take_damage(amount: float, _from: Node3D = null) -> void:
	if not is_alive():
		return
	hp -= amount
	_bar.set_fraction(maxf(hp, 0.0) / Config.mule_hp)
	if hp <= 0.0:
		_path.clear()
		Sfx.play("bell", -9.0, 0.0, 0.0, 1.7)
		fort.message.emit("Your mule is dead" + (" – its load lies beside it" if total() > 0 else ""))


func _process(delta: float) -> void:
	if not is_alive():
		_dead(delta)
		return
	_quiet -= delta
	_wait -= delta
	_think_t -= delta
	if _think_t <= 0.0:
		_think_t = 0.3
		_think()
		_listen()
	var speed := _walk(delta)
	body.update(delta, speed, _heard)
	global_position.y = WorldScript.height_at(global_position)
	if not is_exposed() and hp < Config.mule_hp:
		hp = minf(hp + Config.mule_heal * delta, Config.mule_hp)
		_bar.set_fraction(hp / Config.mule_hp)


## Wohin? Draußen hinter dem Helden her, im Dorf abladen, sonst am Stall stehen.
func _think() -> void:
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	var out: bool = hero.is_alive() and hero.global_position.z < -12.3 and not get_tree().get_first_node_in_group("siege").active
	if out and Lights.below:
		if _far(Gruft.MOUTH) < 40.0:   # es wartet oben am Eingang
			_go(Gruft.MOUTH + Vector3(3.0, 0, 2.0))
		return
	if out:
		var d := _far(hero.global_position)
		if d < 5.0 and is_exposed():
			_take(hero)
		var back := (global_position - hero.global_position) * Vector3(1, 0, 1)
		if d > 3.2:
			_go(hero.global_position + back.normalized() * 2.2)
		return
	if total() > 0 and _wait <= 0.0:
		var site := _needy_site()
		var spot: Vector3 = (site if site else fort.stockpile).global_position
		if _far(spot) < 3.0:
			_unload(site)
		else:
			_go(spot)
		return
	_go(home())


## Sein Platz im Dorf: neben dem ersten Stall, sonst am Lagerplatz.
func home() -> Vector3:
	for b in fort.buildings:
		if b.built and b.is_stall():
			return b.global_position + Vector3(b.footprint().x / 2.0 + 1.0, 0, b.footprint().y / 2.0 + 0.6)
	return fort.stockpile.global_position + Vector3(2.5, 0, 2.0)


func _take(hero: Node3D) -> void:
	var got := 0
	for k in cargo:
		var n := mini(hero.carry[k], room())
		hero.carry[k] -= n
		cargo[k] += n
		got += n
	if got > 0:
		Sfx.play_at("pickup", global_position, -8.0)
		_show()


func _needy_site() -> Node3D:
	for b in fort.construction.sites():
		if _gift(b).values().any(func(n): return n > 0):
			return b
	return null


## Was von der Last auf diese Baustelle passt.
func _gift(b: Node3D) -> Dictionary:
	var out := {}
	for k in ["wood", "stone"]:
		if b.build_cost().has(KEYS[k]):
			out[k] = mini(cargo[k], ceili(b.site_missing(KEYS[k])))
	return out


func _unload(site: Node3D) -> void:
	if site:
		var gift := _gift(site)
		for k in gift:
			cargo[k] -= gift[k]
			site.input[KEYS[k]] = site.input.get(KEYS[k], 0.0) + gift[k]
		site.update_label()
	else:
		var gave := fort.deposit(cargo)
		for k in gave:
			fort.pleas.hero_brought(k, gave[k])
		var parts := gave.keys().filter(func(k): return gave[k] > 0).map(func(k): return "+%d %s" % [gave[k], k])
		if not parts.is_empty():
			fort.message.emit("The mule unloads: " + ", ".join(parts))
		_wait = 20.0 if total() > 0 else 0.0
	Sfx.play_at("pickup", global_position, -4.0)
	_show()


## Horchen: der nächste Gegner in Hörweite, auch weit im Dunkeln.
func _listen() -> void:
	_heard = Vector3.INF
	if not is_exposed() or Lights.below:
		return
	var best := Config.mule_hears
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_alive() and _far(e.global_position) < best:
			best = _far(e.global_position)
			_heard = e.global_position
	if _heard != Vector3.INF:
		if _quiet <= 0.0:
			Sfx.play("bell", -13.0, 0.05, 0.0, 2.4)
		_quiet = 8.0   # erst nach 8 s Stille warnt es neu


func _far(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _go(to: Vector3) -> void:
	if _goal != Vector3.INF and _goal.distance_to(to) < 1.0:
		return
	_goal = to
	_path.clear()
	if is_exposed() != (to.z < -12.3):
		_path = [Resident.GATE_OUT, Resident.GATE_IN] if is_exposed() else [Resident.GATE_IN, Resident.GATE_OUT]
	_path.append(to)
	var first: Vector3 = _path[0]
	if fort.paths_for(first) == fort.paths_for(global_position):
		var way: PackedVector3Array = fort.paths_for(first).route(global_position, first)
		_path = Array(way) + _path


## Ein Bild weit gehen; gibt das Tempo zurück. Je weiter der Held weg ist, desto schneller trabt es.
func _walk(delta: float) -> float:
	while not _path.is_empty() and _far(_path[0]) < 0.35:
		_path.pop_front()
	if _path.is_empty():
		return 0.0
	var left := _far(_path[0]) + (4.0 if _path.size() > 1 else 0.0)
	var speed := clampf(left * 1.6, 0.8, Config.mule_speed if is_exposed() else 2.6)
	var to: Vector3 = (_path[0] - global_position) * Vector3(1, 0, 1)
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-7.0 * delta))
	var step := to.normalized() * minf(speed * delta, to.length())
	global_position += fort.construction.avoid(global_position, _path[0], step)
	return speed


func _show() -> void:
	body.show_load(cargo["wood"] > 0, cargo["food"] + cargo["stone"] > 0)


## Tot: es fällt, die Last bleibt liegen. Der Held nimmt sie auf, wenn er danebensteht; danach versinkt es in der Asche.
func _dead(delta: float) -> void:
	body.fallen = minf(body.fallen + delta / 1.3, 1.0)
	if body.fallen < 1.0:
		body.update(delta, 0.0)
	var hero := get_tree().get_first_node_in_group("player") as Node3D
	if total() > 0 and _far(hero.global_position) < 2.5:
		var got := 0
		for k in cargo:
			var n := mini(cargo[k], hero.capacity() - hero.carry_total())
			cargo[k] -= n
			hero.carry[k] += n
			got += n
		if got > 0:
			Sfx.play("pickup")
			_show()
	if total() == 0:
		_gone += delta
		position.y = WorldScript.height_at(global_position) - maxf(_gone - 6.0, 0.0) * 0.12
		if _gone > 14.0:
			queue_free()


func save_data() -> Dictionary:
	return {"hp": hp, "load": cargo, "pos": [global_position.x, global_position.z]} if is_alive() else {}


func load_data(d: Dictionary) -> void:
	hp = float(d["hp"])
	for k in cargo:
		cargo[k] = int(d["load"].get(k, 0))
	global_position = Vector3(d["pos"][0], 0, d["pos"][1])
	_show()
